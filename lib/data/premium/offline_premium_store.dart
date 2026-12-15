import '../../domain/premium/premium_store.dart';

/// La tienda mientras todo es gratis (D-040): no se conecta a Google Play ni a
/// nada. Sirve para que la Zona de Padres muestre la sección «Premium» a los
/// fundadores (todos, mientras no hay pago) sin tocar Google Play Billing.
class OfflinePremiumStore implements IPremiumStore {
  const OfflinePremiumStore();

  @override
  Future<String?> price() async => null;

  @override
  Future<PremiumOwnership> ownership() async => PremiumOwnership.unknown;

  /// Sin pago publicado no hay nada que comprar.
  @override
  Future<void> buy() async => throw UnsupportedError('Payments are not live');

  @override
  Stream<PurchaseResult> get results => const Stream<PurchaseResult>.empty();
}
