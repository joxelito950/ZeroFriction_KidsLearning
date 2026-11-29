/// Escalera de «Opuestos» (HU-036 4.1 y 4.2): 8 niveles (el 1 es el tutorial),
/// las ocho rondas de HU-051, el sorteo de cada tablero y sus estrellas.
library;

import 'dart:math';

import '../pairs/pair_board.dart';
import '../progress/round_ladder.dart';
import '../settings/game_difficulty.dart';
import 'opposite_catalog.dart';

/// Un nivel: cuántas parejas tiene (tabla 4.1).
final class OppositeLevel {
  const OppositeLevel({required this.number, required this.pairs});

  final int number;
  final int pairs;
}

/// Cómo se juega un nivel de una ronda (tabla 4.2).
final class OppositeRules {
  const OppositeRules({required this.round, required this.level, this.timerDisabled = false});

  final GameDifficulty round;
  final int level;

  /// «Jugar sin tiempo» (HU-030 R3).
  final bool timerDisabled;

  bool _from(GameDifficulty first) => round.index >= first.index;

  /// Dos columnas en bronce y plata (P3); desde oro, mezcladas.
  PairLayout get layout => _from(GameDifficulty.gold) ? PairLayout.mixed : PairLayout.columns;

  /// Cartas sin pareja (P5): una desde esmeralda; en diamante, dos desde el
  /// nivel 5. Nunca en el tutorial.
  int get unpaired {
    if (level == 1 || !_from(GameDifficulty.emerald)) return 0;
    return round == GameDifficulty.diamond && level >= 5 ? 2 : 1;
  }

  /// Sin tiempo en bronce y plata; desde oro, salvo «Jugar sin tiempo».
  bool get timed => _from(GameDifficulty.gold) && !timerDisabled;

  @override
  bool operator ==(Object other) =>
      other is OppositeRules && other.round == round && other.level == level && other.timerDisabled == timerDisabled;

  @override
  int get hashCode => Object.hash(round, level, timerDisabled);
}

abstract final class OppositeLadder {
  static const List<OppositeLevel> levels = [
    OppositeLevel(number: 1, pairs: 2),
    OppositeLevel(number: 2, pairs: 2),
    OppositeLevel(number: 3, pairs: 3),
    OppositeLevel(number: 4, pairs: 3),
    OppositeLevel(number: 5, pairs: 4),
    OppositeLevel(number: 6, pairs: 4),
    OppositeLevel(number: 7, pairs: 5),
    OppositeLevel(number: 8, pairs: 6),
  ];

  static int get maxLevel => levels.last.number;

  /// Sin Premium se juegan bronce y plata (HU-036 8).
  static const GameDifficulty lastFreeRound = GameDifficulty.silver;

  static GameDifficulty playableRound(GameDifficulty round, {required bool premium}) =>
      premium || round.index <= lastFreeRound.index ? round : lastFreeRound;

  static OppositeLevel levelAt(int number) {
    RangeError.checkValueInInterval(number, 1, maxLevel, 'number');
    return levels[number - 1];
  }

  /// Segundos por pareja (4.2): 12 en oro bajando hasta 6 en diamante. En
  /// bronce y plata no se usan: se juegan sin tiempo.
  static int secondsPerPair(GameDifficulty round) => switch (round) {
        GameDifficulty.bronze || GameDifficulty.silver || GameDifficulty.gold => 12,
        GameDifficulty.ruby => 11,
        GameDifficulty.emerald => 10,
        GameDifficulty.sapphire => 9,
        GameDifficulty.obsidian => 7,
        GameDifficulty.diamond => 6,
      };

  /// Límites con los que se llega a los niveles 2 a 8.
  static List<Duration> timeLimitsFor(GameDifficulty round) => [
        for (final OppositeLevel level in levels.skip(1)) Duration(seconds: level.pairs * secondsPerPair(round)),
      ];

  static final RoundLadder rounds = RoundLadder(
    levels: levels.length,
    timeLimits: {for (final GameDifficulty round in GameDifficulty.values) round: timeLimitsFor(round)},
  );
}

/// El sorteo de un tablero (5.2): que nunca haya dos respuestas posibles.
abstract final class OppositeBoard {
  /// Intentos por número de parejas antes de probar con una menos.
  static const int _attempts = 40;

  /// Reparte el tablero de [rules]: las parejas de su nivel (o las que quepan:
  /// en bronce hay 4, y en diamante las cartas sin pareja necesitan conceptos
  /// libres) y sus cartas sin pareja.
  /// - Nunca dos parejas del mismo concepto ni de conceptos que se cruzan.
  ///   Primero con todos los cruces ([OppositeCatalog.strictConflicts]); solo
  ///   si así no caben las parejas del nivel, día y noche con caliente y frío
  ///   ([OppositeCatalog.pairConflicts], 2026-11-29). El tutorial y los
  ///   tableros pequeños nunca los juntan (visto en el emulador: ☀️ y ❄️ en el
  ///   tutorial, con la mano guía encima del ❄️).
  /// - Una carta sin pareja no es del concepto de ninguna otra carta ni se cruza
  ///   con él ([OppositeCatalog.strictConflicts]), y dos cartas sin pareja
  ///   tampoco entre sí.
  static PairBoard<OppositeCard> pick(Random random, OppositeRules rules) {
    final List<OppositePair> available = OppositeCatalog.pairsFor(rules.round);
    for (var count = OppositeLadder.levelAt(rules.level).pairs; count >= 1; count--) {
      for (final List<Set<OppositeConcept>> conflicts in [
        OppositeCatalog.strictConflicts,
        OppositeCatalog.pairConflicts,
      ]) {
        for (var attempt = 0; attempt < _attempts; attempt++) {
          final List<OppositePair> shuffled = List.of(available)..shuffle(random);
          final List<OppositePair> chosen = [];
          for (final OppositePair pair in shuffled) {
            if (chosen.length == count) break;
            if (chosen.any((other) => OppositeCatalog.clash(pair.concept, other.concept, conflicts))) {
              continue;
            }
            chosen.add(pair);
          }
          if (chosen.length < count) continue;
          final List<OppositePair> loose = [];
          for (final OppositePair pair in shuffled) {
            if (loose.length == rules.unpaired) break;
            final bool free = [...chosen, ...loose]
                .every((other) => !OppositeCatalog.clash(pair.concept, other.concept, OppositeCatalog.strictConflicts));
            if (free) loose.add(pair);
          }
          if (loose.length < rules.unpaired) continue;
          return PairBoard<OppositeCard>.deal(
            random,
            // Qué carta de la pareja va a cada lado (dos columnas), al azar.
            pairs: [
              for (final OppositePair pair in chosen)
                random.nextBool() ? (pair.first, pair.second) : (pair.second, pair.first),
            ],
            unpaired: [for (final OppositePair pair in loose) random.nextBool() ? pair.first : pair.second],
            layout: rules.layout,
          );
        }
      }
    }
    throw StateError('No board fits $rules');
  }
}
