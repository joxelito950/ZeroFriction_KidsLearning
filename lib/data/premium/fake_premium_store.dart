import 'dart:async';

import '../../domain/premium/premium_store.dart';

/// Una tienda falsa (HU-006 R11): para los tests y para probar todo lo Premium
/// en la compilación de depuración sin pagar. Nunca llega al *release*.
class FakePremiumStore implements IPremiumStore {
  FakePremiumStore({
    this.ownershipResult = PremiumOwnership.notOwned,
    this.priceText = r'US$ 2.99',
    this.nextPurchase = PurchaseResult.purchased,
  });

  /// Lo que devuelve [ownership].
  PremiumOwnership ownershipResult;

  /// Lo que devuelve [price]; `null` simula la tienda sin conexión.
  String? priceText;

  /// Lo que pasa al comprar.
  PurchaseResult nextPurchase;

  int buyCalls = 0;
  final StreamController<PurchaseResult> _results = StreamController<PurchaseResult>.broadcast();

  @override
  Future<String?> price() async => priceText;

  @override
  Future<PremiumOwnership> ownership() async => ownershipResult;

  @override
  Future<void> buy() async {
    buyCalls++;
    if (nextPurchase == PurchaseResult.purchased) ownershipResult = PremiumOwnership.owned;
    if (nextPurchase == PurchaseResult.pending) ownershipResult = PremiumOwnership.pending;
    _results.add(nextPurchase);
  }

  /// Una compra pendiente que la tienda confirma más tarde (R8).
  void confirmPending() {
    ownershipResult = PremiumOwnership.owned;
    _results.add(PurchaseResult.purchased);
  }

  @override
  Stream<PurchaseResult> get results => _results.stream;

  Future<void> dispose() => _results.close();
}
