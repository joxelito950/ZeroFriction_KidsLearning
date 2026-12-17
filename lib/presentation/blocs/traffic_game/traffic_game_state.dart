import 'package:meta/meta.dart';

import '../../../domain/settings/game_difficulty.dart';
import '../../../domain/traffic/traffic_cycle.dart';
import '../../../domain/vehicles/vehicle_catalog.dart';

/// Fase de un tablero del «Semáforo» (HU-056).
enum TrafficPhase {
  /// Leyendo el progreso guardado.
  loading,

  /// Tablero en juego.
  playing,

  /// Todos los coches aparcados: celebración con las estrellas.
  celebrating,

  /// Se acabó el tiempo: aviso antes de bajar de nivel.
  timeUp,

  /// Tutorial superado (HU-037 R9): invitación a jugar, sin estrellas.
  inviting,
}

/// Qué pasa tras perder por tiempo (HU-037), como en los demás juegos.
enum TrafficLoss { fewerCars, restart, easierRound }

/// Estado de la pantalla del «Semáforo». Lo que se mueve sin parar (coches
/// cruzando, patitos, anillo) lo pinta la calle leyendo
/// `TrafficGameCubit.street`; aquí solo están los cambios que la pantalla
/// necesita oír: luces, salidas, aparcados, prisas, tiempo y fase.
@immutable
class TrafficGameState {
  const TrafficGameState({
    this.phase = TrafficPhase.loading,
    this.round = 0,
    this.level = 1,
    this.timeLimit,
    this.lights = const [],
    this.queues = const [],
    this.parked = 0,
    this.cars = 0,
    this.moves = 0,
    this.rushes = 0,
    this.departures = 0,
    this.lastParked,
    this.rushToken = 0,
    this.calming = const [],
    this.elapsed = Duration.zero,
    this.timerStarted = false,
    this.stars,
    this.medal,
    this.gameRound = GameDifficulty.bronze,
    this.lossKind,
  });

  final TrafficPhase phase;

  /// Número de tablero repartido; cambia con cada tablero nuevo.
  final int round;
  final int level;

  /// Límite del tablero, o `null` sin tiempo.
  final Duration? timeLimit;

  /// La luz de cada carril.
  final List<LightPhase> lights;

  /// La fila de cada carril; el primero es el que sale.
  final List<List<Vehicle>> queues;

  /// Coches aparcados y coches del tablero.
  final int parked;
  final int cars;

  /// Movimientos (HU-039): toques en un coche que cuentan.
  final int moves;

  /// Toques en rojo o ámbar que cuentan (P5).
  final int rushes;

  /// Coches que han salido: sube con cada salida (sonido y lector).
  final int departures;

  /// El último coche que aparcó (lector de pantalla).
  final Vehicle? lastParked;

  /// Sube con cada toque en rojo: el semáforo parpadea suave (3.2).
  final int rushToken;

  /// Por carril: desde el tercer toque seguido en el mismo rojo, el semáforo
  /// respira despacio (3.2).
  final List<bool> calming;

  final Duration elapsed;

  /// El cronómetro arranca con el primer toque.
  final bool timerStarted;

  final int? stars;
  final GameDifficulty? medal;

  /// Ronda en juego: da color a los puntos de nivel.
  final GameDifficulty gameRound;
  final TrafficLoss? lossKind;

  /// Fracción de tiempo restante (1 = barra llena), o `null` sin tiempo.
  double? get remainingFraction {
    final Duration? limit = timeLimit;
    if (limit == null) return null;
    final Duration left = limit - elapsed;
    return left.isNegative ? 0 : left.inMilliseconds / limit.inMilliseconds;
  }

  TrafficGameState copyWith({
    TrafficPhase? phase,
    List<LightPhase>? lights,
    List<List<Vehicle>>? queues,
    int? parked,
    int? moves,
    int? rushes,
    int? departures,
    Vehicle? lastParked,
    int? rushToken,
    List<bool>? calming,
    Duration? elapsed,
    bool? timerStarted,
    int? stars,
    GameDifficulty? medal,
    TrafficLoss? lossKind,
  }) =>
      TrafficGameState(
        phase: phase ?? this.phase,
        round: round,
        level: level,
        timeLimit: timeLimit,
        lights: lights ?? this.lights,
        queues: queues ?? this.queues,
        parked: parked ?? this.parked,
        cars: cars,
        moves: moves ?? this.moves,
        rushes: rushes ?? this.rushes,
        departures: departures ?? this.departures,
        lastParked: lastParked ?? this.lastParked,
        rushToken: rushToken ?? this.rushToken,
        calming: calming ?? this.calming,
        elapsed: elapsed ?? this.elapsed,
        timerStarted: timerStarted ?? this.timerStarted,
        stars: stars ?? this.stars,
        medal: medal ?? this.medal,
        gameRound: gameRound,
        lossKind: lossKind ?? this.lossKind,
      );
}
