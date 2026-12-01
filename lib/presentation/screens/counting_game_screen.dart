import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/memory/memory_ladder.dart';
import '../../domain/counting/counting_catalog.dart';
import '../../domain/counting/counting_ladder.dart';
import '../../domain/pairs/pair_board.dart';
import '../../domain/progress/game_progress.dart';
import '../../domain/progress/helps.dart';
import '../../domain/repositories/i_persistence_repository.dart';
import '../../domain/sound/game_sound.dart';
import '../../l10n/app_localizations.dart';
import '../blocs/counting_game/counting_game_cubit.dart';
import '../blocs/counting_game/counting_game_state.dart';
import '../blocs/play_time/play_time_cubit.dart';
import '../blocs/sound/game_sound_events.dart';
import '../blocs/sound/sound_cubit.dart';
import '../theme/app_palette.dart';
import '../widgets/game_header.dart';
import '../widgets/game_icon.dart';
import '../widgets/gesture_hint.dart';
import '../widgets/memory_level_indicator.dart';
import '../widgets/memory_round_overlay.dart';
import '../widgets/memory_time_bar.dart';
import '../widgets/count_card.dart';
import '../widgets/pair_board_view.dart';
import '../widgets/protected_exit.dart';
import '../widgets/round_style.dart';

/// «Opuestos» (HU-036): juntar cada dibujo con su contrario tocando las dos
/// cartas. Sin botones dentro del juego (D-022); se sale con «atrás» repetido
/// (D-025). Es un juego de tocar: «Arrastrar · Tocar · Ambas» no le afecta.
class CountingGameScreen extends StatelessWidget {
  const CountingGameScreen({super.key, this.random, this.now});

  /// Inyectables para tests: azar del reparto y reloj.
  final Random? random;
  final DateTime Function()? now;

  /// Un tablero ya tocado, o su celebración o su aviso, no se corta al llegar
  /// al límite diario (HU-009 R4). Uno recién repartido, sí.
  static bool boardInProgress(CountingGameState state) => switch (state.phase) {
        CountingPhase.playing => state.play.selected != null || state.moves > 0 || state.timerStarted,
        CountingPhase.celebrating || CountingPhase.timeUp || CountingPhase.inviting => true,
        CountingPhase.loading => false,
      };

  @override
  Widget build(BuildContext context) {
    return BlocProvider<CountingGameCubit>(
      create: (context) =>
          CountingGameCubit(repository: context.read<IPersistenceRepository>(), random: random, now: now)..start(),
      child: const _CountingGameView(),
    );
  }
}

class _CountingGameView extends StatefulWidget {
  const _CountingGameView();

  @override
  State<_CountingGameView> createState() => _CountingGameViewState();
}

class _CountingGameViewState extends State<_CountingGameView> with WidgetsBindingObserver {
  /// Claves por tablero para la mano del tutorial (HU-022): durante la
  /// transición conviven el tablero viejo y el nuevo.
  final Map<int, (GlobalKey, GlobalKey)> _hintKeys = {};

  (GlobalKey, GlobalKey) _hintKeysFor(int round) {
    _hintKeys.removeWhere((key, _) => key < round - 1);
    return _hintKeys.putIfAbsent(round, () => (GlobalKey(), GlobalKey()));
  }

  PlayTimeCubit? _playTime;
  SoundCubit? _sound;
  CountingGameState _previous = const CountingGameState();

  void _onState(CountingGameState state) {
    _playTime?.setBoardInProgress(CountingGameScreen.boardInProgress(state));
    final GameSound? sound = GameSoundEvents.counting(_previous, state);
    if (state.round == _previous.round && state.joinCount > _previous.joinCount) _announcePair(state);
    _previous = state;
    if (sound != null) _sound?.play(sound);
  }

  /// El lector de pantalla dice la pareja: «3 manzanas y 3 peces» (6).
  void _announcePair(CountingGameState state) {
    final (String a, String b) = state.joined!;
    final AppLocalizations l10n = AppLocalizations.of(context);
    SemanticsService.sendAnnouncement(
      View.of(context),
      l10n.countingAnd(
        CountCard.describe(l10n, state.board!.card(a).content),
        CountCard.describe(l10n, state.board!.card(b).content),
      ),
      Directionality.of(context),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _playTime = context.read<PlayTimeCubit?>();
    // El tiempo de esta pantalla cuenta para este juego (HU-034 R3).
    _playTime?.setCurrentGame(GameId.counting);
    _sound = context.read<SoundCubit?>();
  }

  @override
  void dispose() {
    _playTime?.setBoardInProgress(false);
    _playTime?.setCurrentGame(null);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// El cronómetro se pausa con la app en segundo plano.
  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    final CountingGameCubit cubit = context.read<CountingGameCubit>();
    if (lifecycle == AppLifecycleState.resumed) {
      cubit.resume();
    } else {
      cubit.pause();
    }
  }

  /// La carta que enseña la mano del tutorial y su pareja: la primera que
  /// queda sin juntar (en dos columnas, una del primer lado).
  static (String, String)? _hintPair(CountingGameState state) {
    final PairBoard<CountGroup>? board = state.board;
    if (board == null) return null;
    for (final PairCard<CountGroup> card in board.cards) {
      if (card.unpaired || state.play.matched.contains(card.id)) continue;
      return (card.id, board.partnerOf(card.id)!);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      // Como en los otros juegos: los textos crecen hasta 1,3 (TD-007).
      maxScaleFactor: 1.3,
      child: ProtectedExit(
        onExit: () => Navigator.of(context).pop(),
        child: Scaffold(
          body: ColoredBox(
            color: AppPalette.warmCream,
            child: SafeArea(
              child: BlocConsumer<CountingGameCubit, CountingGameState>(
                listener: (_, state) => _onState(state),
                builder: (context, state) {
                  final (GlobalKey firstKey, GlobalKey secondKey) = _hintKeysFor(state.round);
                  final (String, String)? hint = _hintPair(state);
                  return Stack(
                    children: [
                      // Tutorial (HU-022, 3.3): si el niño no toca nada, la mano toca
                      // una carta y después su contraria, solo en el tutorial y en
                      // bronce ([Helps]).
                      GestureHint(
                        boardId: state.round,
                        target: firstKey,
                        gesture: HintGesture.tapThenTap,
                        dragTo: secondKey,
                        enabled: Helps.allowedAt(state.gameRound, state.level) &&
                            state.phase == CountingPhase.playing &&
                            hint != null,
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
                                child: state.board == null
                                    ? const Center(child: CircularProgressIndicator.adaptive())
                                    : AnimatedSwitcher(
                                        duration: const Duration(milliseconds: 400),
                                        child: _Board(
                                          key: ValueKey<int>(state.round),
                                          state: state,
                                          hintKeys: {
                                            if (hint != null) hint.$1: firstKey,
                                            if (hint != null) hint.$2: secondKey,
                                          },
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

  Widget _overlayFor(BuildContext context, CountingGameState state) => switch (state.phase) {
        CountingPhase.celebrating => MemoryCelebration(
            stars: state.stars ?? 0,
            badgeEarned: state.medal != null,
            medal: state.medal,
            message: AppLocalizations.of(context).countingVictoryMessage,
          ),
        CountingPhase.inviting => PlayInvitation(round: state.gameRound),
        CountingPhase.timeUp => MemoryTimeUpNotice(
            loss: switch (state.lossKind) {
              CountingLoss.restart => MemoryLoss.restart,
              CountingLoss.easierRound => MemoryLoss.easierRound,
              _ => MemoryLoss.fewerCards,
            },
            fewerMessage: AppLocalizations.of(context).countingTimeUpFewerPairs,
          ),
        _ => const SizedBox.shrink(),
      };
}

/// Las cartas: cada una con su grupo de objetos en su plantilla (3.4).
class _Board extends StatelessWidget {
  const _Board({super.key, required this.state, required this.hintKeys});

  final CountingGameState state;
  final Map<String, GlobalKey> hintKeys;

  @override
  Widget build(BuildContext context) {
    // El destello uno a uno es una ayuda: tutorial y bronce (P5).
    final bool flash = Helps.allowedAt(state.gameRound, state.level);
    final (String, String)? joined = state.joined;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final CountingGameCubit cubit = context.read<CountingGameCubit>();
    return PairBoardView<CountGroup>(
      keyPrefix: 'counting',
      board: state.board!,
      play: state.play,
      missed: state.missed,
      missToken: state.missCount,
      joined: state.joined,
      joinToken: state.joinCount,
      hintKeys: hintKeys,
      cardBuilder: (context, card, side) => CountCard(
        group: card.content,
        side: side,
        // Al juntarse, sus objetos se iluminan uno a uno, a la vez en las dos.
        flashToken: flash && joined != null && (joined.$1 == card.id || joined.$2 == card.id) ? state.joinCount : 0,
      ),
      semanticLabel: (card) {
        final String name = CountCard.describe(l10n, card.content);
        return state.play.matched.contains(card.id) ? l10n.countingMatchedSemantics(name) : name;
      },
      onTap: cubit.tap,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.state});

  final CountingGameState state;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return GameHeader(
      icon: const GameIcon.counting(key: ValueKey<String>('counting-game-icon'), size: 44),
      title: l10n.countingGameTitle,
      instructions: l10n.countingGameInstructions,
      instructionsMaxLines: 2,
      moves: state.moves,
      levelIndicator: MemoryLevelIndicator(
        level: state.level,
        total: CountingLadder.maxLevel,
        color: RoundStyle.colorOf(state.gameRound),
        rim: RoundStyle.rimOf(state.gameRound),
        round: state.gameRound,
      ),
    );
  }
}
