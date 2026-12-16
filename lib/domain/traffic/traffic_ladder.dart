/// Escalera del juego «Semáforo» (HU-056 4.1 y 4.2): 8 niveles (el 1 es el
/// tutorial), las ocho rondas de HU-051, el tiempo calculado con el ciclo y las
/// estrellas por prisas.
library;

import '../progress/round_ladder.dart';
import '../settings/game_difficulty.dart';
import 'traffic_cycle.dart';

abstract final class TrafficLadder {
  /// Coches de cada nivel, del 1 al 8 (tabla 4.1).
  static const List<int> cars = [2, 3, 3, 4, 4, 5, 5, 6];

  static int get maxLevel => cars.length;

  static int carsAt(int level) {
    RangeError.checkValueInInterval(level, 1, maxLevel, 'level');
    return cars[level - 1];
  }

  /// Sin Premium y fuera de una edición se juegan bronce y plata (sección 8).
  static const GameDifficulty lastFreeRound = GameDifficulty.silver;

  static GameDifficulty playableRound(GameDifficulty round, {required bool premium, required bool edition}) =>
      premium || edition || round.index <= lastFreeRound.index ? round : lastFreeRound;

  /// Lo que se multiplica el tiempo de los ciclos: 1,5 en oro y 1,2 en
  /// diamante (4.2), en pasos iguales. Bronce y plata no tienen tiempo.
  static double slack(GameDifficulty round) {
    final int fromGold = (round.index - GameDifficulty.gold.index).clamp(0, 5);
    return 1.5 - 0.06 * fromGold;
  }

  /// El límite de un tablero de [carsOnBoard] coches: los ciclos que hacen
  /// falta para mandarlos todos, por [slack], y siempre al menos un ciclo
  /// entero de sobra. Con dos carriles, cada uno lleva la mitad.
  static Duration limitFor(TrafficRules rules, int carsOnBoard) {
    final int perLane = (carsOnBoard / rules.lanes).ceil();
    final int cycles = (perLane / rules.carsPerGreen).ceil();
    final int cycle = rules.longestCycle.inMilliseconds;
    final double withSlack = cycles * cycle * slack(rules.round);
    final int milliseconds = withSlack > (cycles + 1) * cycle ? withSlack.ceil() : (cycles + 1) * cycle;
    return Duration(seconds: (milliseconds / 1000).ceil());
  }

  static final RoundLadder _normal = _ladder(slow: false);
  static final RoundLadder _slow = _ladder(slow: true);

  /// Las ocho rondas. Con el lector de pantalla las luces duran el doble, y el
  /// tiempo también (sección 6).
  static RoundLadder rounds({bool slow = false}) => slow ? _slow : _normal;

  static RoundLadder _ladder({required bool slow}) => RoundLadder(
        levels: maxLevel,
        timeLimits: {
          for (final GameDifficulty round in GameDifficulty.values)
            round: [
              for (int level = 2; level <= maxLevel; level++)
                limitFor(TrafficRules(round: round, slow: slow), carsAt(level)),
            ],
        },
      );
}

/// Estrellas de un tablero (P5): cuenta como prisa cada toque en rojo o ámbar
/// que cuenta. Con N coches, 3★ con N ÷ 2 prisas o menos (hacia arriba), 2★
/// hasta N y 1★ con más.
abstract final class TrafficStars {
  static const int max = 3;

  static int forWin({required int cars, required int rushes}) {
    RangeError.checkValueInInterval(cars, 1, 99, 'cars');
    RangeError.checkNotNegative(rushes, 'rushes');
    if (rushes <= (cars / 2).ceil()) return 3;
    if (rushes <= cars) return 2;
    return 1;
  }
}
