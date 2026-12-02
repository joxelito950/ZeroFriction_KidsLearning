import 'dart:async';
import 'dart:math';

import 'package:bloc/bloc.dart';

import '../../../domain/entities/parental_settings.dart';
import '../../../domain/opposites/opposite_catalog.dart';
import '../../../domain/opposites/opposite_ladder.dart';
import '../../../domain/pairs/pair_board.dart';
import '../../../domain/progress/game_progress.dart';
import '../../../domain/progress/round_ladder.dart';
import '../../../domain/progress/star_decay.dart';
import '../../../domain/repositories/i_persistence_repository.dart';
import '../../../domain/settings/access_policy.dart';
import '../../../domain/settings/game_difficulty.dart';
import 'opposites_game_state.dart';

/// «Opuestos» (HU-036): tableros por nivel y ronda, toques con [PairPlay],
/// fallos, estrellas, tiempo desde el oro, guardado del progreso y paso
/// automático, como «Clasificar».
class OppositesGameCubit extends Cubit<OppositesGameState> {
  OppositesGameCubit({required IPersistenceRepository repository, Random? random, DateTime Function()? now})
      : _repository = repository,
        _random = random ?? Random(),
        _now = now ?? DateTime.now,
        super(const OppositesGameState());

  static const Duration tick = Duration(milliseconds: 100);
  static const Duration celebrationDuration = Duration(seconds: 2);
  static const Duration invitationDuration = Duration(milliseconds: 1500);
  static const Duration timeUpDuration = Duration(milliseconds: 2500);

  /// La celebración espera a que la última pareja termine su saltito.
  static const Duration lastJoinDelay = Duration(milliseconds: 500);

  final IPersistenceRepository _repository;
  final Random _random;
  final DateTime Function() _now;

  /// Premium (o todo gratis durante la prueba cerrada, D-040).
  bool _premium = false;

  static final RoundLadder _ladder = OppositeLadder.rounds;

  GameProgress _progress = GameProgress.initial();
  RoundPosition _position = GameProgress.initial().position;
  OppositeRules _rules = const OppositeRules(round: GameDifficulty.bronze, level: 1);
  Timer? _ticker;
  Timer? _transition;
  bool _paused = false;

  /// Lee el progreso, aplica la pérdida de estrellas (D-037) y reparte el
  /// tablero guardado.
  Future<void> start() async {
    try {
      _progress = await _repository.readGameProgress(GameId.opposites);
      await _settleStars();
    } catch (error, stackTrace) {
      addError(error, stackTrace);
    }
    final bool timerDisabled = await _readTimerDisabled();
    if (isClosed) return;
    _deal(_progress.position, timerDisabled: timerDisabled);
  }

  Future<void> _settleStars() async {
    ParentalSettings settings = ParentalSettings.initial;
    try {
      settings = await _repository.readParentalSettings();
    } catch (error, stackTrace) {
      if (!isClosed) addError(error, stackTrace);
    }
    _progress = StarDecay.settle(_progress, settings: settings, now: _now());
    await _saveProgress();
  }

  /// «Jugar sin tiempo» solo cuenta con Premium (HU-030 R11).
  Future<bool> _readTimerDisabled() async {
    try {
      final ParentalSettings settings = await _repository.readParentalSettings();
      final bool premium =
          AccessPolicy.hasPremium(purchased: (await _repository.readUserProfile())?.hasPremium ?? false);
      _premium = premium;
      return settings.timerDisabled && premium;
    } catch (error, stackTrace) {
      if (!isClosed) addError(error, stackTrace);
      return false;
    }
  }

  /// El niño toca la carta [id] (HU-036 3.2). Devuelve qué pasó.
  PairTapOutcome tap(String id) {
    final PairBoard<OppositeCard>? board = state.board;
    // Ya completo (la celebración espera al saltito), no se toca nada más.
    if (board == null || state.phase != OppositesPhase.playing || board.isComplete(state.play.matched)) {
      return PairTapOutcome.ignored;
    }
    final String? first = state.play.selected;
    final (PairPlay play, PairTapOutcome outcome) = state.play.tap(board, id);
    if (outcome == PairTapOutcome.ignored) return outcome;
    _startTimerIfNeeded();
    switch (outcome) {
      case PairTapOutcome.matched:
        emit(state.copyWith(play: play, joined: (first!, id), joinCount: state.joinCount + 1));
        if (board.isComplete(play.matched)) _win();
      case PairTapOutcome.missed:
        emit(state.copyWith(play: play, missed: (first!, id), missCount: state.missCount + 1));
      default:
        emit(state.copyWith(play: play));
    }
    return outcome;
  }

  void pause() => _paused = true;

  void resume() => _paused = false;

  void _deal(RoundPosition saved, {required bool timerDisabled}) {
    _stopTimer();
    // Sin Premium, del oro en adelante se juega la plata; lo ganado se conserva.
    final GameDifficulty round = OppositeLadder.playableRound(saved.round, premium: _premium);
    final bool downgraded = round != saved.round;
    final int level = downgraded ? RoundLadder.firstTimedLevel : saved.level.clamp(1, OppositeLadder.maxLevel);
    _rules = OppositeRules(round: round, level: level, timerDisabled: timerDisabled);
    _position = RoundPosition(
      round: round,
      level: level,
      timeLimit: _ladder.limitFor(round, level, timed: _rules.timed),
      tutorialFalls: downgraded ? 0 : saved.tutorialFalls,
    );
    emit(OppositesGameState(
      phase: OppositesPhase.playing,
      round: state.round + 1,
      level: level,
      timeLimit: _position.timeLimit,
      board: OppositeBoard.pick(_random, _rules),
      gameRound: round,
    ));
  }

  void _startTimerIfNeeded() {
    if (state.timeLimit == null || state.timerStarted) return;
    emit(state.copyWith(timerStarted: true));
    _ticker = Timer.periodic(tick, (_) => _onTick());
  }

  void _onTick() {
    if (_paused || state.phase != OppositesPhase.playing) return;
    final Duration elapsed = state.elapsed + tick;
    if (elapsed >= state.timeLimit!) {
      _timeUp();
    } else {
      emit(state.copyWith(elapsed: elapsed));
    }
  }

  void _win() {
    _stopTimer();
    final RoundPosition won = _position;
    // El tutorial no da estrellas (HU-037 P2).
    final int stars = won.isTutorial ? 0 : PairStars.forWin(pairs: state.board!.pairs, fails: state.fails);
    final RoundStep step = _ladder.afterWin(won, timed: _rules.timed);
    _progress = _progress.recordWin(won: won, stars: stars, step: step, at: _now());
    unawaited(_saveProgress());
    _transition?.cancel();
    // La última pareja se junta antes de la celebración.
    _transition = Timer(lastJoinDelay, () {
      if (isClosed) return;
      if (step.fromTutorial) {
        emit(state.copyWith(phase: OppositesPhase.inviting));
        _scheduleNext(invitationDuration, step.next);
        return;
      }
      emit(state.copyWith(phase: OppositesPhase.celebrating, stars: stars, medal: step.medal));
      _scheduleNext(celebrationDuration, step.next);
    });
  }

  void _timeUp() {
    _stopTimer();
    final RoundStep step = _ladder.afterLoss(_position, timed: _rules.timed);
    _progress = _progress.recordLoss(lost: _position, step: step, at: _now());
    unawaited(_saveProgress());
    emit(state.copyWith(
      phase: OppositesPhase.timeUp,
      elapsed: state.timeLimit,
      lossKind: step.droppedRound
          ? OppositesLoss.easierRound
          : step.retry
              ? OppositesLoss.restart
              : OppositesLoss.fewerPairs,
    ));
    _scheduleNext(timeUpDuration, step.next);
  }

  /// Antes del tablero siguiente se vuelve a leer «Jugar sin tiempo».
  void _scheduleNext(Duration delay, RoundPosition next) {
    _transition?.cancel();
    _transition = Timer(delay, () async {
      if (isClosed) return;
      final bool timerDisabled = await _readTimerDisabled();
      if (isClosed) return;
      _deal(next, timerDisabled: timerDisabled);
    });
  }

  Future<void> _saveProgress() async {
    try {
      await _repository.saveGameProgress(GameId.opposites, _progress);
    } catch (error, stackTrace) {
      if (!isClosed) addError(error, stackTrace);
    }
  }

  void _stopTimer() {
    _ticker?.cancel();
    _ticker = null;
  }

  @override
  Future<void> close() {
    _stopTimer();
    _transition?.cancel();
    return super.close();
  }
}
