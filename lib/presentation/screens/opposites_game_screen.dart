import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/memory/memory_ladder.dart';
import '../../domain/opposites/opposite_catalog.dart';
import '../../domain/opposites/opposite_ladder.dart';
import '../../domain/pairs/pair_board.dart';
import '../../domain/progress/game_progress.dart';
import '../../domain/progress/helps.dart';
import '../../domain/repositories/i_persistence_repository.dart';
import '../../domain/sound/game_sound.dart';
import '../../l10n/app_localizations.dart';
import '../blocs/opposites_game/opposites_game_cubit.dart';
import '../blocs/opposites_game/opposites_game_state.dart';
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
import '../widgets/pair_board_view.dart';
import '../widgets/protected_exit.dart';
import '../widgets/round_style.dart';

/// «Opuestos» (HU-036): juntar cada dibujo con su contrario tocando las dos
/// cartas. Sin botones dentro del juego (D-022); se sale con «atrás» repetido
/// (D-025). Es un juego de tocar: «Arrastrar · Tocar · Ambas» no le afecta.
class OppositesGameScreen extends StatelessWidget {
  const OppositesGameScreen({super.key, this.random, this.now});

  /// Inyectables para tests: azar del reparto y reloj.
  final Random? random;
  final DateTime Function()? now;

  /// Un tablero ya tocado, o su celebración o su aviso, no se corta al llegar
  /// al límite diario (HU-009 R4). Uno recién repartido, sí.
  static bool boardInProgress(OppositesGameState state) => switch (state.phase) {
        OppositesPhase.playing => state.play.selected != null || state.moves > 0 || state.timerStarted,
        OppositesPhase.celebrating || OppositesPhase.timeUp || OppositesPhase.inviting => true,
        OppositesPhase.loading => false,
      };

  @override
  Widget build(BuildContext context) {
    return BlocProvider<OppositesGameCubit>(
      create: (context) =>
          OppositesGameCubit(repository: context.read<IPersistenceRepository>(), random: random, now: now)..start(),
      child: const _OppositesGameView(),
    );
  }
}

class _OppositesGameView extends StatefulWidget {
  const _OppositesGameView();

  @override
  State<_OppositesGameView> createState() => _OppositesGameViewState();
}

class _OppositesGameViewState extends State<_OppositesGameView> with WidgetsBindingObserver {
  /// Claves por tablero para la mano del tutorial (HU-022): durante la
  /// transición conviven el tablero viejo y el nuevo.
  final Map<int, (GlobalKey, GlobalKey)> _hintKeys = {};

  (GlobalKey, GlobalKey) _hintKeysFor(int round) {
    _hintKeys.removeWhere((key, _) => key < round - 1);
    return _hintKeys.putIfAbsent(round, () => (GlobalKey(), GlobalKey()));
  }

  PlayTimeCubit? _playTime;
  SoundCubit? _sound;
  OppositesGameState _previous = const OppositesGameState();

  void _onState(OppositesGameState state) {
    _playTime?.setBoardInProgress(OppositesGameScreen.boardInProgress(state));
    final GameSound? sound = GameSoundEvents.opposites(_previous, state);
    if (state.round == _previous.round && state.joinCount > _previous.joinCount) _announcePair(state);
    _previous = state;
    if (sound != null) _sound?.play(sound);
  }

  /// El lector de pantalla dice la pareja: «Sol y luna: día y noche» (6).
  void _announcePair(OppositesGameState state) {
    final (String a, String b) = state.joined!;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final OppositeCard first = state.board!.card(a).content;
    final OppositeCard second = state.board!.card(b).content;
    SemanticsService.sendAnnouncement(
      View.of(context),
      l10n.oppositesPairSemantics(
        l10n.oppositesCardName(first.name),
        l10n.oppositesCardName(second.name),
        l10n.oppositesConceptName(OppositeCatalog.pairOf(first).concept.name),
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
    _playTime?.setCurrentGame(GameId.opposites);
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
    final OppositesGameCubit cubit = context.read<OppositesGameCubit>();
    if (lifecycle == AppLifecycleState.resumed) {
      cubit.resume();
    } else {
      cubit.pause();
    }
  }

  /// La carta que enseña la mano del tutorial y su pareja: la primera que
  /// queda sin juntar (en dos columnas, una del primer lado).
  static (String, String)? _hintPair(OppositesGameState state) {
    final PairBoard<OppositeCard>? board = state.board;
    if (board == null) return null;
    for (final PairCard<OppositeCard> card in board.cards) {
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
              child: BlocConsumer<OppositesGameCubit, OppositesGameState>(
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
                            state.phase == OppositesPhase.playing &&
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

  Widget _overlayFor(BuildContext context, OppositesGameState state) => switch (state.phase) {
        OppositesPhase.celebrating => MemoryCelebration(
            stars: state.stars ?? 0,
            badgeEarned: state.medal != null,
            medal: state.medal,
            message: AppLocalizations.of(context).oppositesVictoryMessage,
          ),
        OppositesPhase.inviting => PlayInvitation(round: state.gameRound),
        OppositesPhase.timeUp => MemoryTimeUpNotice(
            loss: switch (state.lossKind) {
              OppositesLoss.restart => MemoryLoss.restart,
              OppositesLoss.easierRound => MemoryLoss.easierRound,
              _ => MemoryLoss.fewerCards,
            },
            fewerMessage: AppLocalizations.of(context).oppositesTimeUpFewerPairs,
          ),
        _ => const SizedBox.shrink(),
      };
}

/// Las cartas: el emoji grande en el centro de cada una (sección 7).
class _Board extends StatelessWidget {
  const _Board({super.key, required this.state, required this.hintKeys});

  final OppositesGameState state;
  final Map<String, GlobalKey> hintKeys;

  /// El emoji ocupa esta parte de la carta.
  static const double emojiFraction = 0.6;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final OppositesGameCubit cubit = context.read<OppositesGameCubit>();
    return PairBoardView<OppositeCard>(
      keyPrefix: 'opposites',
      board: state.board!,
      play: state.play,
      missed: state.missed,
      missToken: state.missCount,
      joined: state.joined,
      joinToken: state.joinCount,
      hintKeys: hintKeys,
      cardBuilder: (context, card, side) => Text(
        card.content.symbol,
        textAlign: TextAlign.center,
        textScaler: TextScaler.noScaling,
        style: TextStyle(fontSize: side * emojiFraction, height: 1.15),
      ),
      semanticLabel: (card) {
        final String name = l10n.oppositesCardName(card.content.name);
        return state.play.matched.contains(card.id) ? l10n.oppositesMatchedSemantics(name) : name;
      },
      onTap: cubit.tap,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.state});

  final OppositesGameState state;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return GameHeader(
      icon: const GameIcon.opposites(key: ValueKey<String>('opposites-game-icon'), size: 44),
      title: l10n.oppositesGameTitle,
      instructions: l10n.oppositesGameInstructions,
      instructionsMaxLines: 2,
      moves: state.moves,
      levelIndicator: MemoryLevelIndicator(
        level: state.level,
        total: OppositeLadder.maxLevel,
        color: RoundStyle.colorOf(state.gameRound),
        rim: RoundStyle.rimOf(state.gameRound),
        round: state.gameRound,
      ),
    );
  }
}
