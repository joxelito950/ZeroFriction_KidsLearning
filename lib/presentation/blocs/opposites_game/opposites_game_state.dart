import 'package:meta/meta.dart';

import '../../../domain/opposites/opposite_catalog.dart';
import '../../../domain/pairs/pair_board.dart';
import '../../../domain/settings/game_difficulty.dart';

/// Fase de un tablero de «Opuestos» (HU-036).
enum OppositesPhase {
  /// Leyendo el progreso guardado.
  loading,

  /// Tablero en juego.
  playing,

  /// Tablero completado: celebración con las estrellas.
  celebrating,

  /// Se acabó el tiempo: aviso antes de bajar de nivel.
  timeUp,

  /// Tutorial superado (HU-037 R9): invitación a jugar, sin estrellas.
  inviting,
}

/// Qué pasa tras perder por tiempo (HU-037), como en los otros juegos.
enum OppositesLoss { fewerPairs, restart, easierRound }

/// Estado inmutable de la pantalla de «Opuestos».
@immutable
class OppositesGameState {
  const OppositesGameState({
    this.phase = OppositesPhase.loading,
    this.round = 0,
    this.level = 1,
    this.timeLimit,
    this.board,
    this.play = const PairPlay(),
    this.missed,
    this.missCount = 0,
    this.joined,
    this.joinCount = 0,
    this.elapsed = Duration.zero,
    this.timerStarted = false,
    this.stars,
    this.medal,
    this.gameRound = GameDifficulty.bronze,
    this.lossKind,
  });

  final OppositesPhase phase;

  /// Número de tablero repartido; cambia con cada tablero nuevo.
  final int round;
  final int level;

  /// Límite del tablero, o `null` sin tiempo (bronce, plata, tutorial o
  /// «Jugar sin tiempo»).
  final Duration? timeLimit;
  final PairBoard<OppositeCard>? board;

  /// La carta elegida, las emparejadas, los fallos y los movimientos.
  final PairPlay play;

  /// Las dos cartas del último fallo (vaivén) y cuántos fallos van.
  final (String, String)? missed;
  final int missCount;

  /// Las dos cartas de la última pareja (saltito) y cuántas van.
  final (String, String)? joined;
  final int joinCount;

  final Duration elapsed;

  /// El cronómetro arranca al tocar la primera carta.
  final bool timerStarted;

  /// Estrellas del tablero recién completado.
  final int? stars;

  /// Medalla de la ronda recién completada.
  final GameDifficulty? medal;

  /// Ronda en juego: da color a los puntos de nivel.
  final GameDifficulty gameRound;
  final OppositesLoss? lossKind;

  int get fails => play.fails;
  int get moves => play.moves;

  /// Fracción de tiempo restante (1 = barra llena), o `null` sin tiempo.
  double? get remainingFraction {
    final Duration? limit = timeLimit;
    if (limit == null) return null;
    final Duration left = limit - elapsed;
    return left.isNegative ? 0 : left.inMilliseconds / limit.inMilliseconds;
  }

  OppositesGameState copyWith({
    OppositesPhase? phase,
    PairPlay? play,
    (String, String)? missed,
    int? missCount,
    (String, String)? joined,
    int? joinCount,
    Duration? elapsed,
    bool? timerStarted,
    int? stars,
    GameDifficulty? medal,
    OppositesLoss? lossKind,
  }) =>
      OppositesGameState(
        phase: phase ?? this.phase,
        round: round,
        level: level,
        timeLimit: timeLimit,
        board: board,
        play: play ?? this.play,
        missed: missed ?? this.missed,
        missCount: missCount ?? this.missCount,
        joined: joined ?? this.joined,
        joinCount: joinCount ?? this.joinCount,
        elapsed: elapsed ?? this.elapsed,
        timerStarted: timerStarted ?? this.timerStarted,
        stars: stars ?? this.stars,
        medal: medal ?? this.medal,
        gameRound: gameRound,
        lossKind: lossKind ?? this.lossKind,
      );
}
