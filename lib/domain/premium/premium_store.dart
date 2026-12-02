/// Premium (HU-006): un único pago, gestionado por la tienda (Google Play hoy,
/// otras tiendas después, HU-015). La app nunca ve datos de pago (R4).
library;

/// Identificador del producto en la tienda (P2). **No se puede cambiar** una
/// vez creado en Play Console, y nunca se crea un segundo producto: todo lo
/// Premium presente y futuro cuelga de este (D-039).
const String premiumProductId = 'premium';

/// Lo que dice la tienda de la compra de esta cuenta.
enum PremiumOwnership {
  /// Comprado y confirmado.
  owned,

  /// Pagado con un medio que tarda (efectivo, transferencia): Premium llega
  /// cuando la tienda lo confirme (R8).
  pending,

  /// La cuenta no tiene la compra (nunca compró, o se reembolsó, R7).
  notOwned,

  /// No se pudo preguntar (sin conexión, tienda no disponible): se usa lo
  /// último guardado (R6).
  unknown,
}

/// Lo que pasó con una compra iniciada en este teléfono.
enum PurchaseResult {
  /// Comprada y confirmada (la tienda ya hizo el `acknowledge`, R9).
  purchased,

  /// Pagada con un medio que tarda (R8).
  pending,

  /// El adulto cerró la hoja de pago: no es un error (R12).
  canceled,

  /// La tienda falló (sin conexión, error de Google Play).
  failed,
}

/// La tienda (R10): la de Google Play en el teléfono y una falsa en los tests
/// y en la compilación de depuración (R11).
abstract interface class IPremiumStore {
  /// El precio en la moneda del teléfono, tal como lo da la tienda (R3), o
  /// `null` si la tienda no responde.
  Future<String?> price();

  /// Pregunta a la tienda si la cuenta tiene Premium (R5, R7).
  Future<PremiumOwnership> ownership();

  /// Abre la hoja de pago de la tienda. El resultado llega por [results].
  Future<void> buy();

  /// Los resultados de las compras, también los que llegan más tarde (una
  /// compra pendiente que se confirma, R8).
  Stream<PurchaseResult> get results;
}
