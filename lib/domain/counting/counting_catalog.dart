/// Contenido de «¿Cuántos hay?» (HU-026 sección 5) y las plantillas que
/// colocan cada grupo dentro de su carta (3.4). Solo Emoji 5.0 o anterior y
/// sin ZWJ, para Android 8 (D-024, D-026).
library;

/// Temáticas (P3): desde oro, las dos cartas de una pareja son objetos
/// distintos de la misma temática; desde esmeralda, de temáticas distintas.
enum CountTheme { food, animals, nature, toys }

/// Un objeto: algo que se lee como «uno» (fuera 🍒, 🍇, 👀…). La clave de
/// `countingObjectName` es su nombre.
enum CountObject {
  apple('🍎', CountTheme.food),
  tangerine('🍊', CountTheme.food),
  lemon('🍋', CountTheme.food),
  strawberry('🍓', CountTheme.food),
  pear('🍐', CountTheme.food),
  cookie('🍪', CountTheme.food),
  fish('🐟', CountTheme.animals),
  ladybug('🐞', CountTheme.animals),
  chick('🐤', CountTheme.animals),
  dog('🐶', CountTheme.animals),
  cat('🐱', CountTheme.animals),
  duck('🦆', CountTheme.animals),
  blossom('🌸', CountTheme.nature),
  sunflower('🌻', CountTheme.nature),
  mushroom('🍄', CountTheme.nature),
  star('⭐', CountTheme.nature),
  moon('🌙', CountTheme.nature),
  balloon('🎈', CountTheme.toys),
  soccerBall('⚽', CountTheme.toys),
  car('🚗', CountTheme.toys);

  const CountObject(this.symbol, this.theme);

  final String symbol;
  final CountTheme theme;

  static List<CountObject> ofTheme(CountTheme theme) => [
        for (final CountObject object in values)
          if (object.theme == theme) object,
      ];
}

/// Cómo se colocan los objetos de una carta (3.4).
enum CountPattern {
  /// Como los puntos de un dado (2 y 3 en diagonal, 4 en cuadrado, 5 con
  /// centro, 6 en dos filas de 3).
  dice,

  /// En fila, como mucho 3 por fila (decidido el 2026-11-30: a 28 dp no cabe
  /// una fila de 4 o 5): el 4 como 3 + 1 y el 5 como 3 + 2, alineados a la
  /// izquierda, y el 6 en dos filas de 3.
  row,

  /// Sueltos: posiciones algo irregulares, 3 plantillas por cantidad hechas
  /// fuera de la app con la separación mínima. El 5 solo admite unas pocas
  /// formas (pirámide, pirámide invertida y zigzag) y el 6, dos filas de 3.
  scattered,
}

/// Lo que pinta una carta: sus objetos (uno por posición; en diamante pueden
/// mezclarse), su plantilla y, en los sueltos, cuál de sus 3 variantes.
final class CountGroup {
  const CountGroup({required this.objects, this.pattern = CountPattern.dice, this.variant = 0});

  final List<CountObject> objects;
  final CountPattern pattern;
  final int variant;

  int get quantity => objects.length;

  /// Un solo tipo de objeto en la carta (siempre, salvo en diamante).
  bool get uniform => objects.toSet().length == 1;

  CountGroup withPattern(CountPattern pattern, {int variant = 0}) =>
      CountGroup(objects: objects, pattern: pattern, variant: variant);
}

/// Las plantillas (3.4): posiciones fijas, nunca al azar, como fracciones del
/// lado de la carta (0 a 1, el centro de cada objeto), y el lado del objeto.
abstract final class CountTemplates {
  /// Lado de cada objeto respecto al hueco de la carta (sin su borde). Con 10
  /// cartas, en el compacto en horizontal, ese hueco mide unos 105 dp: así el
  /// objeto mide 28,4 dp, por encima del mínimo de la sección 3.4 (medido el
  /// 2026-11-30).
  static const double objectFraction = 0.27;

  /// Separación mínima entre objetos: el 30 % del objeto (3.4).
  static const double minGap = 0.3;

  /// Variantes de los sueltos por cantidad.
  static const int scatteredVariants = 3;

  static const double _a = 0.148;
  static const double _b = 0.5;
  static const double _c = 0.852;
  static const double _top = 0.32;
  static const double _bottom = 0.68;

  static const List<(double, double)> _twoRows = [
    (_a, _top), (_b, _top), (_c, _top), (_a, _bottom), (_b, _bottom), (_c, _bottom), //
  ];

  /// Los sueltos, por cantidad (1 a 6) y variante.
  static const List<List<List<(double, double)>>> _scattered = [
    [
      [(0.23, 0.5)],
      [(0.51, 0.76)],
      [(0.7, 0.53)],
    ],
    [
      [(0.29, 0.32), (0.84, 0.8)],
      [(0.51, 0.2), (0.72, 0.85)],
      [(0.18, 0.65), (0.77, 0.22)],
    ],
    [
      [(0.3, 0.56), (0.66, 0.24), (0.83, 0.77)],
      [(0.17, 0.49), (0.58, 0.33), (0.77, 0.74)],
      [(0.3, 0.26), (0.45, 0.75), (0.85, 0.44)],
    ],
    [
      [(0.2, 0.54), (0.28, 0.16), (0.59, 0.78), (0.76, 0.34)],
      [(0.23, 0.75), (0.42, 0.2), (0.71, 0.84), (0.78, 0.37)],
      [(0.15, 0.6), (0.27, 0.24), (0.7, 0.4), (0.79, 0.85)],
    ],
    [
      [(_a, 0.25), (_b, 0.25), (_c, 0.25), (0.32, 0.7), (0.68, 0.7)],
      [(0.32, 0.3), (0.68, 0.3), (_a, 0.75), (_b, 0.75), (_c, 0.75)],
      [(_a, 0.2), (_b, 0.4), (_c, 0.2), (0.32, 0.8), (0.68, 0.8)],
    ],
    [_twoRows, _twoRows, _twoRows],
  ];

  /// Los centros de los [quantity] objetos de una carta.
  static List<(double, double)> positions(CountPattern pattern, int quantity, {int variant = 0}) {
    RangeError.checkValueInInterval(quantity, 1, 6, 'quantity');
    if (quantity == 6) return _twoRows;
    return switch (pattern) {
      CountPattern.dice => switch (quantity) {
          1 => const [(_b, _b)],
          2 => const [(_a, _a), (_c, _c)],
          3 => const [(_a, _a), (_b, _b), (_c, _c)],
          4 => const [(_a, _a), (_c, _a), (_a, _c), (_c, _c)],
          _ => const [(_a, _a), (_c, _a), (_b, _b), (_a, _c), (_c, _c)],
        },
      CountPattern.row => switch (quantity) {
          1 => const [(_b, _b)],
          2 => const [(0.3, _b), (0.7, _b)],
          3 => const [(_a, _b), (_b, _b), (_c, _b)],
          4 => const [(_a, _top), (_b, _top), (_c, _top), (_a, _bottom)],
          _ => const [(_a, _top), (_b, _top), (_c, _top), (_a, _bottom), (_b, _bottom)],
        },
      CountPattern.scattered => _scattered[quantity - 1][variant % scatteredVariants],
    };
  }
}
