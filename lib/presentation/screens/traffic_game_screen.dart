import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/progress/game_progress.dart';
import '../../domain/progress/helps.dart';
import '../../domain/repositories/i_persistence_repository.dart';
import '../../domain/memory/memory_ladder.dart';
import '../../domain/sound/game_sound.dart';
import '../../domain/traffic/traffic_cycle.dart';
import '../../domain/traffic/traffic_ladder.dart';
import '../../domain/traffic/traffic_street.dart';
import '../../l10n/app_localizations.dart';
import '../blocs/how_to_play/how_to_play_cubit.dart';
import '../blocs/play_time/play_time_cubit.dart';
import '../blocs/sound/game_sound_events.dart';
import '../blocs/sound/sound_cubit.dart';
import '../blocs/traffic_game/traffic_game_cubit.dart';
import '../blocs/traffic_game/traffic_game_state.dart';
import '../theme/app_palette.dart';
import '../widgets/game_header.dart';
import '../widgets/game_icon.dart';
import '../widgets/gesture_hint.dart';
import '../widgets/memory_level_indicator.dart';
import '../widgets/memory_round_overlay.dart';
import '../widgets/memory_time_bar.dart';
import '../widgets/protected_exit.dart';
import '../widgets/round_style.dart';
import '../widgets/traffic_street_view.dart';

/// El «Semáforo» (HU-056): con verde, el niño toca y los coches cruzan; con
/// rojo, se esperan mientras cruzan los patitos. Sin botones dentro del juego
/// (D-022); se sale con «atrás» repetido (D-025). Es un juego de tocar:
/// «Arrastrar · Tocar · Ambas» no le afecta (P4).
class TrafficGameScreen extends StatelessWidget {
  const TrafficGameScreen({super.key, this.random, this.now});

  /// Inyectables para tests: azar del reparto y reloj.
  final Random? random;
  final DateTime Function()? now;

  /// Un tablero ya tocado, o su celebración o su aviso, no se corta al llegar
  /// al límite diario (HU-009 R4). Uno recién repartido, sí.
  static bool boardInProgress(TrafficGameState state) => switch (state.phase) {
        TrafficPhase.playing => state.moves > 0 || state.timerStarted,
        TrafficPhase.celebrating || TrafficPhase.timeUp || TrafficPhase.inviting => true,
        TrafficPhase.loading => false,
      };

  @override
  Widget build(BuildContext context) {
    // Con el lector de pantalla, las luces duran el doble (6). Se mira al
    // entrar en el juego.
    final bool slow = MediaQuery.accessibleNavigationOf(context);
    return BlocProvider<TrafficGameCubit>(
      create: (context) => TrafficGameCubit(
        repository: context.read<IPersistenceRepository>(),
        random: random,
        now: now,
        slow: slow,
      )..start(),
      child: const _TrafficGameView(),
    );
  }
}

class _TrafficGameView extends StatefulWidget {
  const _TrafficGameView();

  @override
  State<_TrafficGameView> createState() => _TrafficGameViewState();
}

class _TrafficGameViewState extends State<_TrafficGameView>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  /// El reloj del juego: cada fotograma pasa al cubit lo que avanzó.
  late final Ticker _ticker = createTicker(_onFrame);
  Duration _lastFrame = Duration.zero;

  /// Avisa a la calle de que se repinte, sin reconstruir el resto.
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);

  final Map<int, GlobalKey> _hintKeys = {};

  GlobalKey _hintKeyFor(int round) {
    _hintKeys.removeWhere((key, _) => key < round - 1);
    return _hintKeys.putIfAbsent(round, GlobalKey.new);
  }

  PlayTimeCubit? _playTime;
  SoundCubit? _sound;
  TrafficGameState _previous = const TrafficGameState();

  /// Cuántas veces se ha puesto verde el primer carril en este tablero: la
  /// mano del tutorial toca cada vez (3.3).
  int _greens = 0;

  void _onFrame(Duration elapsed) {
    final Duration delta = elapsed - _lastFrame;
    _lastFrame = elapsed;
    context.read<TrafficGameCubit>().advance(delta);
    _frame.value++;
  }

  void _onState(TrafficGameState state) {
    _playTime?.setBoardInProgress(TrafficGameScreen.boardInProgress(state));
    final GameSound? sound = GameSoundEvents.traffic(_previous, state);
    if (state.round != _previous.round) _greens = 0;
    if (state.round == _previous.round) _announce(state);
    if (state.lights.isNotEmpty &&
        state.lights.first == LightPhase.green &&
        (_previous.lights.isEmpty || _previous.lights.first != LightPhase.green || state.round != _previous.round)) {
      _greens++;
    }
    _previous = state;
    if (sound != null) _sound?.play(sound);
  }

  /// El lector de pantalla dice cada aparcado (6); los cambios de luz los
  /// anuncia la región viva del semáforo.
  void _announce(TrafficGameState state) {
    if (state.parked <= _previous.parked || state.lastParked == null) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    SemanticsService.sendAnnouncement(
      View.of(context),
      l10n.trafficCarParked(l10n.vehiclesVehicleName(state.lastParked!.name)),
      Directionality.of(context),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _playTime = context.read<PlayTimeCubit?>();
    // El tiempo de esta pantalla cuenta para este juego (HU-034 R3).
    _playTime?.setCurrentGame(GameId.trafficLight);
    _sound = context.read<SoundCubit?>();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    _playTime?.setBoardInProgress(false);
    _playTime?.setCurrentGame(null);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// La calle se para con la app en segundo plano.
  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    final TrafficGameCubit cubit = context.read<TrafficGameCubit>();
    if (lifecycle == AppLifecycleState.resumed) {
      cubit.resume();
    } else {
      cubit.pause();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool leftHanded = context.select<HowToPlayCubit?, bool>((cubit) => cubit?.state.leftHanded ?? false);
    return MediaQuery.withClampedTextScaling(
      // Como en los otros juegos: los textos crecen hasta 1,3 (TD-007).
      maxScaleFactor: 1.3,
      child: ProtectedExit(
        onExit: () => Navigator.of(context).pop(),
        child: Scaffold(
          body: ColoredBox(
            color: AppPalette.warmCream,
            child: SafeArea(
              child: BlocConsumer<TrafficGameCubit, TrafficGameState>(
                listener: (_, state) => _onState(state),
                builder: (context, state) {
                  final GlobalKey hintKey = _hintKeyFor(state.round);
                  final TrafficGameCubit cubit = context.read<TrafficGameCubit>();
                  final TrafficStreet? street = cubit.street;
                  return Stack(
                    children: [
                      // Tutorial (3.3): la mano espera quieta y abierta junto a la
                      // fila mientras está en rojo y toca en cuanto se pone verde.
                      GestureHint(
                        boardId: state.round,
                        target: hintKey,
                        gesture: HintGesture.waitThenTap,
                        holding: state.lights.isNotEmpty && state.lights.first.stops,
                        playToken: _greens,
                        enabled: Helps.allowedAt(state.gameRound, state.level) &&
                            state.phase == TrafficPhase.playing &&
                            state.queues.isNotEmpty &&
                            state.queues.first.isNotEmpty,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _Header(state: state),
                              if (state.remainingFraction case final double fraction) ...[
                                const SizedBox(height: 10),
                                MemoryTimeBar(fraction: fraction),
                              ],
                              const SizedBox(height: 12),
                              Expanded(
                                child: street == null
                                    ? const Center(child: CircularProgressIndicator.adaptive())
                                    : ValueListenableBuilder<int>(
                                        valueListenable: _frame,
                                        builder: (context, _, __) => Column(
                                          children: [
                                            for (int lane = 0; lane < street.lanes; lane++)
                                              Expanded(
                                                child: Padding(
                                                  padding: EdgeInsets.only(top: lane == 0 ? 0 : 12),
                                                  child: TrafficLaneView(
                                                    key: ValueKey<String>('traffic-lane-${state.round}-$lane'),
                                                    street: street,
                                                    lane: lane,
                                                    light: street.lightAt(lane),
                                                    onTap: () => cubit.tap(lane),
                                                    rushToken: state.rushToken,
                                                    calming: lane < state.calming.length && state.calming[lane],
                                                    leftHanded: leftHanded,
                                                    firstCarKey: lane == 0 ? hintKey : null,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: _overlayFor(context, state),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _overlayFor(BuildContext context, TrafficGameState state) => switch (state.phase) {
        TrafficPhase.celebrating => MemoryCelebration(
            stars: state.stars ?? 0,
            badgeEarned: state.medal != null,
            medal: state.medal,
            message: AppLocalizations.of(context).trafficVictoryMessage,
          ),
        TrafficPhase.inviting => PlayInvitation(round: state.gameRound),
        TrafficPhase.timeUp => MemoryTimeUpNotice(
            loss: switch (state.lossKind) {
              TrafficLoss.restart => MemoryLoss.restart,
              TrafficLoss.easierRound => MemoryLoss.easierRound,
              _ => MemoryLoss.fewerCards,
            },
            fewerMessage: AppLocalizations.of(context).trafficTimeUpFewerCars,
          ),
        _ => const SizedBox.shrink(),
      };
}

class _Header extends StatelessWidget {
  const _Header({required this.state});

  final TrafficGameState state;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return GameHeader(
      icon: const GameIcon.trafficLight(key: ValueKey<String>('traffic-game-icon'), size: 44),
      title: l10n.trafficGameTitle,
      instructions: l10n.trafficGameInstructions,
      instructionsMaxLines: 2,
      moves: state.moves,
      levelIndicator: MemoryLevelIndicator(
        level: state.level,
        total: TrafficLadder.maxLevel,
        color: RoundStyle.colorOf(state.gameRound),
        rim: RoundStyle.rimOf(state.gameRound),
        round: state.gameRound,
      ),
    );
  }
}
