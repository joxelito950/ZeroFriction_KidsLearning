/// Contenido de «Opuestos» (HU-036 sección 5): las parejas de contrarios, sus
/// conceptos y qué conceptos no pueden convivir en un tablero. Solo Emoji 5.0
/// o anterior y sin ZWJ, para Android 8 (D-024, D-026).
library;

import '../settings/game_difficulty.dart';

/// Un concepto de contrarios. Las variantes (☕/🍦 de caliente y frío)
/// comparten concepto: nunca dos parejas del mismo concepto en un tablero
/// (el 🐘 también podría ir con la 🐜).
enum OppositeConcept {
  dayNight,
  hotCold,
  bigSmall,
  happySad,
  fastSlow,
  oldYoung,
  openClosed,
  asleepAwake,
}

/// Una carta: su emoji y su nombre para el lector de pantalla (la clave de
/// `oppositesCardName`).
enum OppositeCard {
  sun('☀️'),
  moon('🌙'),
  fire('🔥'),
  snowflake('❄️'),
  elephant('🐘'),
  mouse('🐁'),
  happy('😄'),
  sad('😢'),
  hare('🐇'),
  turtle('🐢'),
  grandpa('👴'),
  baby('👶'),
  coffee('☕'),
  iceCream('🍦'),
  whale('🐳'),
  ant('🐜'),
  rocket('🚀'),
  snail('🐌'),
  openBook('📖'),
  closedBook('📕'),
  asleep('😴'),
  awake('😃');

  const OppositeCard(this.symbol);

  final String symbol;
}

/// Una pareja de contrarios (tabla 5.1) y la ronda desde la que sale (4.2).
final class OppositePair {
  const OppositePair(this.first, this.second, this.concept, this.from);

  final OppositeCard first;
  final OppositeCard second;
  final OppositeConcept concept;
  final GameDifficulty from;
}

abstract final class OppositeCatalog {
  /// Las parejas seguras de la tabla 5.1 (1 a 11). Las dudosas (12 a 14) van en
  /// la entrega 3, solo en diamante y tras la validación con niños (P4).
  static const List<OppositePair> pairs = [
    OppositePair(OppositeCard.sun, OppositeCard.moon, OppositeConcept.dayNight, GameDifficulty.bronze),
    OppositePair(OppositeCard.fire, OppositeCard.snowflake, OppositeConcept.hotCold, GameDifficulty.bronze),
    OppositePair(OppositeCard.elephant, OppositeCard.mouse, OppositeConcept.bigSmall, GameDifficulty.bronze),
    OppositePair(OppositeCard.happy, OppositeCard.sad, OppositeConcept.happySad, GameDifficulty.bronze),
    OppositePair(OppositeCard.hare, OppositeCard.turtle, OppositeConcept.fastSlow, GameDifficulty.silver),
    OppositePair(OppositeCard.grandpa, OppositeCard.baby, OppositeConcept.oldYoung, GameDifficulty.silver),
    OppositePair(OppositeCard.coffee, OppositeCard.iceCream, OppositeConcept.hotCold, GameDifficulty.ruby),
    OppositePair(OppositeCard.whale, OppositeCard.ant, OppositeConcept.bigSmall, GameDifficulty.ruby),
    OppositePair(OppositeCard.rocket, OppositeCard.snail, OppositeConcept.fastSlow, GameDifficulty.ruby),
    OppositePair(OppositeCard.openBook, OppositeCard.closedBook, OppositeConcept.openClosed, GameDifficulty.emerald),
    OppositePair(OppositeCard.asleep, OppositeCard.awake, OppositeConcept.asleepAwake, GameDifficulty.emerald),
  ];

  /// Las parejas de una ronda: las suyas y las de las anteriores.
  static List<OppositePair> pairsFor(GameDifficulty round) => [
        for (final OppositePair pair in pairs)
          if (pair.from.index <= round.index) pair
      ];

  /// Conceptos que se cruzan y no conviven entre **parejas** de un tablero
  /// (5.2): todo son caras. Día y noche **sí** convive con caliente y frío
  /// (decidido el 2026-11-29: el niño lo resuelve por descarte, y si no, no
  /// caben las parejas de la tabla 4.1).
  static const List<Set<OppositeConcept>> pairConflicts = [
    {OppositeConcept.happySad, OppositeConcept.asleepAwake},
  ];

  /// Una **carta sin pareja** tampoco puede parecer contraria de ninguna otra
  /// (5.2), así que con ella valen todos los cruces, también día y noche con
  /// caliente y frío (un ☀️ suelto con un ❄️ en el tablero parecería pareja).
  static const List<Set<OppositeConcept>> strictConflicts = [
    ...pairConflicts,
    {OppositeConcept.dayNight, OppositeConcept.hotCold},
  ];

  /// La pareja de [card] (cada carta está en una sola).
  static OppositePair pairOf(OppositeCard card) =>
      pairs.firstWhere((pair) => pair.first == card || pair.second == card);

  static bool clash(OppositeConcept a, OppositeConcept b, List<Set<OppositeConcept>> conflicts) =>
      a == b || conflicts.any((group) => group.contains(a) && group.contains(b));
}
