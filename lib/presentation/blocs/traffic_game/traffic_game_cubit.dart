import 'dart:async';
import 'dart:math';

import 'package:bloc/bloc.dart';

import '../../../domain/entities/parental_settings.dart';
import '../../../domain/news/edition_check.dart';
import '../../../domain/progress/game_progress.dart';
import '../../../domain/progress/round_ladder.dart';
import '../../../domain/progress/star_decay.dart';
import '../../../domain/repositories/i_persistence_repository.dart';
import '../../../domain/settings/access_policy.dart';
import '../../../domain/settings/game_difficulty.dart';
import '../../../domain/traffic/traffic_cycle.dart';
import '../../../domain/traffic/traffic_ladder.dart';
import '../../../domain/traffic/traffic_street.dart';
import '../../../domain/vehicles/vehicle_catalog.dart';
import 'traffic_game_state.dart';

/// El «Semáforo» (HU-056): reparte la calle de cada nivel y ronda, la hace
/// avanzar con el tiempo que le pasa la pantalla ([advance]), recibe los
/// toques ([tap]) y guarda el progreso como los demás juegos.
///
/// No tiene reloj propio: la pantalla le pasa lo que avanzó cada fotograma.
/// Así, con la app en segundo plano o con otra pantalla encima, la calle se
/// para sola.
class TrafficGameCubit extends Cubit<TrafficGameState> {
  TrafficGameCubit({
    required IPersistenceRepository repository,
    Random? random,
    DateTime Function()? now,
    this.slow = false,
  })  : _repository = repository,
        _random = random ?? Random(),
        _now = now ?? DateTime.now,
        super(const TrafficGameState());

  static const Duration celebrationDuration = Duration(seconds: 2);
  static const Duration invitationDuration = Duration(milliseconds: 1500);
  static const Duration timeUpDuration = Duration(milliseconds: 2500);

  /// Lo más que avanza la calle en un fotograma: tras volver de segundo plano
  /// el primer fotograma trae todo el tiempo de fuera, y no cuenta.
  static const Duration longestFrame = Duration(milliseconds: 100);

  /// Cada cuánto se avisa del tiempo a la barra.
  static const Duration timeBarStep = Duration(milliseconds: 100);

  final IPersistenceRepository _repository;
  final Random _random;
  final DateTime Function() _now;

  /// Con el lector de pantalla, las luces y el tiempo duran el doble (6).
  final bool slow;

  bool _premium = false;
  bool _edition = false;

  GameProgress _progress = GameProgress.initial();
  RoundPosition _position = GameProgress.initial().position;
  TrafficRules _rules = const TrafficRules(round: GameDifficulty.bronze);
  TrafficStreet? _street;
  Timer? _transition;
  bool _paused = false;
  Duration _clock = Duration.zero;

  RoundLadder get _ladder => TrafficLadder.rounds(slow: slow);

  /// La calle del tablero en juego, para pintar lo que se mueve.
  TrafficStreet? get street => _street;

  TrafficRules get rules => _rules;

  Future<void> start() async {
    try {
      _progress = await _repository.readGameProgress(GameId.trafficLight);
      await _settleStars();
    } catch (error, stackTrace) {
      addError(error, stackTrace);
    }
    _edition = (await EditionCheck.openNow(_repository, now: _now())).contains(GameId.trafficLight);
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

  void pause() => _paused = true;

  void resume() => _paused = false;

  /// El niño toca un coche de la fila de [lane] (P4: cualquiera de la fila).
  TrafficTap tap(int lane) {
    final TrafficStreet? street = _street;
    if (street == null || state.phase != TrafficPhase.playing) return TrafficTap.empty;
    final TrafficTap outcome = street.tap(lane);
    if (outcome == TrafficTap.empty) return outcome;
    emit(state.copyWith(
      timerStarted: state.timeLimit != null || state.timerStarted,
      moves: street.moves,
      rushes: street.rushes,
      queues: _queues(street),
      departures: state.departures + (outcome == TrafficTap.departed ? 1 : 0),
      rushToken: state.rushToken + (outcome == TrafficTap.rush ? 1 : 0),
      calming: _calming(street),
    ));
    return outcome;
  }

  /// Pasa [delta] de tiempo de juego: cambian las luces, aparcan los coches y
  /// corre el cronómetro.
  void advance(Duration delta) {
    final TrafficStreet? street = _street;
    if (street == null || _paused || state.phase != TrafficPhase.playing || delta <= Duration.zero) return;
    final Duration step = delta > longestFrame ? longestFrame : delta;
    _clock += step;
    if (state.timerStarted) _elapsed += step;
    final List<CrossingCar> arrived = street.advanceTo(_clock);
    final List<LightPhase> lights = [for (int lane = 0; lane < street.lanes; lane++) street.lightAt(lane)];
    final List<bool> calming = _calming(street);
    final bool tickBar = _elapsed.inMilliseconds ~/ timeBarStep.inMilliseconds !=
        state.elapsed.inMilliseconds ~/ timeBarStep.inMilliseconds;
    // Sin cambios visibles no se emite: la calle se repinta sola.
    if (arrived.isNotEmpty || tickBar || !_same(lights, state.lights) || !_same(calming, state.calming)) {
      emit(state.copyWith(
        lights: lights,
        calming: calming,
        parked: street.parked.length,
        lastParked: arrived.isEmpty ? null : arrived.last.vehicle,
        elapsed: _elapsed,
      ));
    }
    if (street.done) {
      _win();
    } else if (state.timeLimit case final Duration limit when _elapsed >= limit) {
      _timeUp();
    }
  }

  /// Tiempo del cronómetro, al día aunque la barra se avise cada décima.
  Duration _elapsed = Duration.zero;

  static bool _same<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static List<List<Vehicle>> _queues(TrafficStreet street) => [for (final queue in street.queues) List.of(queue)];

  static List<bool> _calming(TrafficStreet street) =>
      [for (int lane = 0; lane < street.lanes; lane++) street.isCalming(lane)];

  void _deal(RoundPosition saved, {required bool timerDisabled}) {
    _transition?.cancel();
    final GameDifficulty round = TrafficLadder.playableRound(saved.round, premium: _premium, edition: _edition);
    final bool downgraded = round != saved.round;
    _rules = TrafficRules(round: round, timerDisabled: timerDisabled, slow: slow);
    final int level = downgraded ? RoundLadder.firstTimedLevel : saved.level.clamp(1, TrafficLadder.maxLevel);
    _position = RoundPosition(
      round: round,
      level: level,
      timeLimit: _ladder.limitFor(round, level, timed: _rules.timed),
      tutorialFalls: downgraded ? 0 : saved.tutorialFalls,
    );
    final TrafficStreet street = TrafficStreet.deal(
      count: TrafficLadder.carsAt(level),
      rules: _rules,
      random: Random(_random.nextInt(1 << 31)),
    );
    _street = street;
    _clock = Duration.zero;
    _elapsed = Duration.zero;
    emit(TrafficGameState(
      phase: TrafficPhase.playing,
      round: state.round + 1,
      level: level,
      timeLimit: _position.timeLimit,
      lights: [for (int lane = 0; lane < street.lanes; lane++) street.lightAt(lane)],
      queues: _queues(street),
      cars: TrafficLadder.carsAt(level),
      calming: List.filled(street.lanes, false),
      gameRound: round,
    ));
  }

  void _win() {
    final RoundPosition won = _position;
    final int stars = won.isTutorial ? 0 : TrafficStars.forWin(cars: state.cars, rushes: state.rushes);
    final RoundStep step = _ladder.afterWin(won, timed: _rules.timed);
    _progress = _progress.recordWin(won: won, stars: stars, step: step, at: _now());
    unawaited(_saveProgress());
    if (step.fromTutorial) {
      emit(state.copyWith(phase: TrafficPhase.inviting));
      _scheduleNext(invitationDuration, step.next);
      return;
    }
    emit(state.copyWith(phase: TrafficPhase.celebrating, stars: stars, medal: step.medal));
    _scheduleNext(celebrationDuration, step.next);
  }

  void _timeUp() {
    final RoundStep step = _ladder.afterLoss(_position, timed: _rules.timed);
    _progress = _progress.recordLoss(lost: _position, step: step, at: _now());
    unawaited(_saveProgress());
    emit(state.copyWith(
      phase: TrafficPhase.timeUp,
      elapsed: state.timeLimit,
      lossKind: step.droppedRound
          ? TrafficLoss.easierRound
          : step.retry
              ? TrafficLoss.restart
              : TrafficLoss.fewerCars,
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
      await _repository.saveGameProgress(GameId.trafficLight, _progress);
    } catch (error, stackTrace) {
      if (!isClosed) addError(error, stackTrace);
    }
  }

  @override
  Future<void> close() {
    _transition?.cancel();
    return super.close();
  }
}
