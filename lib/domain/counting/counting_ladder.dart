/// Escalera de «¿Cuántos hay?» (HU-026 4.1 y 4.2): 8 niveles (el 1 es el
/// tutorial), las ocho rondas de HU-051 y el sorteo de cada tablero. Se juega
/// con el motor de parejas a la vista de HU-036.
library;

import 'dart:math';

import '../pairs/pair_board.dart';
import '../progress/round_ladder.dart';
import '../settings/game_difficulty.dart';
import 'counting_catalog.dart';

/// Un nivel: cuántas parejas pide (tabla 4.1).
final class CountingLevel {
  const CountingLevel({required this.number, required this.pairs});

  final int number;
  final int pairs;
}

/// Qué objetos llevan las cartas (tabla 4.2 y P3, P4).
enum CountObjects {
  /// Bronce y plata: el mismo objeto en todo el tablero; solo cambia cuántos.
  same,

  /// Oro y rubí: una temática por tablero, y las dos cartas de una pareja con
  /// objetos distintos de ella (3 manzanas y 3 peras).
  sameTheme,

  /// Esmeralda a obsidiana: las dos cartas de una pareja, de temáticas sin
  /// relación (3 manzanas y 3 peces).
  unrelated,

  /// Diamante: además, una carta puede mezclar dos objetos (🍎🐟🍎).
  mixed,
}

/// Cómo se colocan los objetos en las cartas de una ronda (tabla 4.2).
enum CountLayouts {
  /// Bronce a rubí: dado en las dos cartas de la pareja.
  dice,

  /// Esmeralda: una carta en dado y su pareja en fila.
  diceAndRow,

  /// Zafiro: dado o fila en cada carta, al azar.
  diceOrRow,

  /// Obsidiana y diamante: sueltos.
  scattered,
}

/// Cómo se juega un nivel de una ronda (tabla 4.2).
final class CountingRules {
  const CountingRules({required this.round, required this.level, this.timerDisabled = false});

  final GameDifficulty round;
  final int level;

  /// «Jugar sin tiempo» (HU-030 R3).
  final bool timerDisabled;

  bool _from(GameDifficulty first) => round.index >= first.index;

  /// La cantidad más alta: 3 en bronce, 4 en plata, 5 desde oro y 6 solo en
  /// diamante (P2).
  int get maxQuantity => switch (round) {
        GameDifficulty.bronze => 3,
        GameDifficulty.silver => 4,
        GameDifficulty.diamond => 6,
        _ => 5,
      };

  CountObjects get objects {
    if (round == GameDifficulty.diamond) return CountObjects.mixed;
    if (_from(GameDifficulty.emerald)) return CountObjects.unrelated;
    if (_from(GameDifficulty.gold)) return CountObjects.sameTheme;
    return CountObjects.same;
  }

  CountLayouts get layouts => switch (round) {
        GameDifficulty.emerald => CountLayouts.diceAndRow,
        GameDifficulty.sapphire => CountLayouts.diceOrRow,
        GameDifficulty.obsidian || GameDifficulty.diamond => CountLayouts.scattered,
        _ => CountLayouts.dice,
      };

  /// En bronce y plata, el sorteo evita cantidades vecinas (1 y 3 antes que
  /// 1 y 2).
  bool get avoidNeighbours => !_from(GameDifficulty.gold);

  /// En zafiro, el 3, el 4 y el 5 juntos.
  bool get highTrio => round == GameDifficulty.sapphire;

  /// Parejas del tablero: las del nivel, sin pasar de las cantidades de la
  /// ronda (cada cantidad sale dos veces exactas).
  int get pairs => min(CountingLadder.levelAt(level).pairs, maxQuantity);

  /// Sin tiempo en bronce y plata; desde oro, salvo «Jugar sin tiempo».
  bool get timed => _from(GameDifficulty.gold) && !timerDisabled;

  @override
  bool operator ==(Object other) =>
      other is CountingRules && other.round == round && other.level == level && other.timerDisabled == timerDisabled;

  @override
  int get hashCode => Object.hash(round, level, timerDisabled);
}

abstract final class CountingLadder {
  static const List<CountingLevel> levels = [
    CountingLevel(number: 1, pairs: 2),
    CountingLevel(number: 2, pairs: 2),
    CountingLevel(number: 3, pairs: 3),
    CountingLevel(number: 4, pairs: 3),
    CountingLevel(number: 5, pairs: 4),
    CountingLevel(number: 6, pairs: 4),
    CountingLevel(number: 7, pairs: 5),
    CountingLevel(number: 8, pairs: 5),
  ];

  static int get maxLevel => levels.last.number;

  /// Sin Premium se juegan bronce y plata (HU-026 8).
  static const GameDifficulty lastFreeRound = GameDifficulty.silver;

  static GameDifficulty playableRound(GameDifficulty round, {required bool premium}) =>
      premium || round.index <= lastFreeRound.index ? round : lastFreeRound;

  static CountingLevel levelAt(int number) {
    RangeError.checkValueInInterval(number, 1, maxLevel, 'number');
    return levels[number - 1];
  }

  /// Segundos por pareja, como Opuestos (4.2): 12 en oro bajando a 6 en
  /// diamante. En bronce y plata no se usan.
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
        for (final CountingLevel level in levels.skip(1))
          Duration(seconds: CountingRules(round: round, level: level.number).pairs * secondsPerPair(round)),
      ];

  static final RoundLadder rounds = RoundLadder(
    levels: levels.length,
    timeLimits: {for (final GameDifficulty round in GameDifficulty.values) round: timeLimitsFor(round)},
  );
}

/// El sorteo de un tablero (3.4, 4.2): cada cantidad sale exactamente dos
/// veces, así que ninguna pareja tiene otra respuesta.
abstract final class CountingBoard {
  static PairBoard<CountGroup> pick(Random random, CountingRules rules) {
    final List<int> quantities = _quantities(random, rules);
    final List<(CountGroup, CountGroup)> pairs = switch (rules.objects) {
      CountObjects.same => _same(random, quantities),
      CountObjects.sameTheme => _sameTheme(random, quantities),
      CountObjects.unrelated => _unrelated(random, quantities, mix: false),
      CountObjects.mixed => _unrelated(random, quantities, mix: true),
    };
    return PairBoard<CountGroup>.deal(
      random,
      pairs: [for (final (CountGroup a, CountGroup b) in pairs) _place(random, rules.layouts, a, b)],
      layout: PairLayout.mixed,
    );
  }

  /// Las disposiciones de las dos cartas de una pareja (tabla 4.2).
  static (CountGroup, CountGroup) _place(Random random, CountLayouts layouts, CountGroup a, CountGroup b) {
    CountPattern either() => random.nextBool() ? CountPattern.dice : CountPattern.row;
    int variant() => random.nextInt(CountTemplates.scatteredVariants);
    return switch (layouts) {
      CountLayouts.dice => (a, b),
      CountLayouts.diceAndRow =>
        random.nextBool() ? (a, b.withPattern(CountPattern.row)) : (a.withPattern(CountPattern.row), b),
      CountLayouts.diceOrRow => (a.withPattern(either()), b.withPattern(either())),
      CountLayouts.scattered => (
          a.withPattern(CountPattern.scattered, variant: variant()),
          b.withPattern(CountPattern.scattered, variant: variant()),
        ),
    };
  }

  /// Las cantidades del tablero, distintas entre sí.
  static List<int> _quantities(Random random, CountingRules rules) {
    final int count = rules.pairs;
    final List<int> all = [for (var q = 1; q <= rules.maxQuantity; q++) q];
    if (rules.highTrio && count >= 3) {
      final List<int> rest = all.where((q) => q < 3 || q > 5).toList()..shuffle(random);
      return [3, 4, 5, ...rest.take(count - 3)]..shuffle(random);
    }
    if (!rules.avoidNeighbours) return (List.of(all)..shuffle(random)).take(count).toList();
    // Entre todas las combinaciones, una de las que tienen menos vecinas.
    final List<List<int>> options = _combinations(all, count);
    int neighbours(List<int> set) => [
          for (final q in set)
            if (set.contains(q + 1)) q
        ].length;
    final int fewest = options.map(neighbours).reduce(min);
    final List<List<int>> best = options.where((set) => neighbours(set) == fewest).toList();
    return List.of(best[random.nextInt(best.length)])..shuffle(random);
  }

  static List<List<int>> _combinations(List<int> items, int k) {
    if (k == 0) return [[]];
    if (items.length < k) return [];
    final int head = items.first;
    final List<int> tail = items.sublist(1);
    return [
      for (final List<int> rest in _combinations(tail, k - 1)) [head, ...rest],
      ..._combinations(tail, k),
    ];
  }

  static CountGroup _uniform(CountObject object, int quantity) =>
      CountGroup(objects: List<CountObject>.filled(quantity, object));

  /// Bronce y plata: un solo objeto para todo el tablero.
  static List<(CountGroup, CountGroup)> _same(Random random, List<int> quantities) {
    final CountObject object = CountObject.values[random.nextInt(CountObject.values.length)];
    return [for (final int q in quantities) (_uniform(object, q), _uniform(object, q))];
  }

  /// Oro y rubí: una temática; cada pareja, dos objetos distintos de ella.
  static List<(CountGroup, CountGroup)> _sameTheme(Random random, List<int> quantities) {
    final List<CountObject> theme = CountObject.ofTheme(CountTheme.values[random.nextInt(CountTheme.values.length)]);
    return [
      for (final int q in quantities)
        if ((List.of(theme)..shuffle(random)) case [final CountObject a, final CountObject b, ...])
          (_uniform(a, q), _uniform(b, q)),
    ];
  }

  /// Desde esmeralda: cada pareja, de dos temáticas distintas, y en el tablero
  /// objetos distintos (nunca 🍎 en dos cartas que no son pareja). En
  /// diamante, una carta de cada pareja con 2 o más objetos mezcla dos.
  static List<(CountGroup, CountGroup)> _unrelated(Random random, List<int> quantities, {required bool mix}) {
    final List<CountObject> pool = List.of(CountObject.values)..shuffle(random);
    CountObject take(bool Function(CountObject) ok) {
      final CountObject object = pool.firstWhere(ok, orElse: () => pool.first);
      pool.remove(object);
      return object;
    }

    final List<(CountGroup, CountGroup)> pairs = [];
    for (final int q in quantities) {
      final CountObject a = take((_) => true);
      final CountObject b = take((object) => object.theme != a.theme);
      CountGroup first = _uniform(a, q);
      if (mix && q >= 2) {
        final CountObject c = take((object) => object.theme != a.theme && object.theme != b.theme);
        // Al menos uno de cada; el resto, al azar, en posiciones al azar.
        final int ofC = 1 + random.nextInt(q - 1);
        first = CountGroup(objects: [...List.filled(q - ofC, a), ...List.filled(ofC, c)]..shuffle(random));
      }
      pairs.add(random.nextBool() ? (first, _uniform(b, q)) : (_uniform(b, q), first));
    }
    return pairs;
  }
}
