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
}

/// Lo que pinta una carta: sus objetos (uno por posición; en diamante pueden
/// mezclarse) y su plantilla. La cantidad es cuántos hay.
final class CountGroup {
  const CountGroup({required this.objects, this.pattern = CountPattern.dice});

  final List<CountObject> objects;
  final CountPattern pattern;

  int get quantity => objects.length;

  /// Un solo tipo de objeto en la carta (siempre, salvo en diamante).
  bool get uniform => objects.toSet().length == 1;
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

  static const double _a = 0.148;
  static const double _b = 0.5;
  static const double _c = 0.852;

  /// Los centros de los [quantity] objetos de una carta.
  static List<(double, double)> positions(CountPattern pattern, int quantity) {
    RangeError.checkValueInInterval(quantity, 1, 6, 'quantity');
    return switch (quantity) {
      1 => const [(_b, _b)],
      2 => const [(_a, _a), (_c, _c)],
      3 => const [(_a, _a), (_b, _b), (_c, _c)],
      4 => const [(_a, _a), (_c, _a), (_a, _c), (_c, _c)],
      5 => const [(_a, _a), (_c, _a), (_b, _b), (_a, _c), (_c, _c)],
      // Dos filas de 3 (P2).
      _ => const [(_a, 0.32), (_b, 0.32), (_c, 0.32), (_a, 0.68), (_b, 0.68), (_c, 0.68)],
    };
  }
}
