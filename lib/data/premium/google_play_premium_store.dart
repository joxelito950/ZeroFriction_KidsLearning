import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../../domain/premium/premium_store.dart';

/// Las compras que la cuenta ya tiene en la tienda, o `null` si no se pudo
/// preguntar (sin conexión, Google Play no disponible).
typedef PastPurchasesQuery = Future<List<PurchaseDetails>?> Function();

/// Premium con Google Play Billing (HU-006 entrega 2), sobre `in_app_purchase`.
///
/// - El precio y la hoja de pago los da Google Play (R3, R4).
/// - Cada compra se confirma (`completePurchase`, el `acknowledge` de Google)
///   al recibirla; si no, Google la reembolsa a los 3 días (R9).
/// - «¿Tiene la compra?» pregunta a Google Play por las compras de la cuenta:
///   sirve para restaurar en otro teléfono (R5) y para notar un reembolso (R7).
class GooglePlayPremiumStore implements IPremiumStore {
  GooglePlayPremiumStore({InAppPurchase? inAppPurchase, PastPurchasesQuery? pastPurchases})
      : _iap = inAppPurchase ?? InAppPurchase.instance {
    _pastPurchases = pastPurchases ?? _queryAndroidPastPurchases;
    // Desde el arranque: una compra pendiente puede confirmarse en cualquier
    // momento, también con la Zona de Padres cerrada (R8).
    _subscription =
        _iap.purchaseStream.listen(_onPurchases, onError: (Object _) => _results.add(PurchaseResult.failed));
  }

  final InAppPurchase _iap;
  late final PastPurchasesQuery _pastPurchases;
  late final StreamSubscription<List<PurchaseDetails>> _subscription;
  final StreamController<PurchaseResult> _results = StreamController<PurchaseResult>.broadcast();
  ProductDetails? _product;

  @override
  Stream<PurchaseResult> get results => _results.stream;

  @override
  Future<String?> price() async => (await _premium())?.price;

  @override
  Future<void> buy() async {
    final ProductDetails? product = await _premium();
    if (product == null) {
      _results.add(PurchaseResult.failed);
      return;
    }
    // Un pago único, no consumible (R1): queda en la cuenta para siempre.
    await _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product));
  }

  @override
  Future<PremiumOwnership> ownership() async {
    try {
      if (!await _iap.isAvailable()) return PremiumOwnership.unknown;
      final List<PurchaseDetails>? purchases = await _pastPurchases();
      if (purchases == null) return PremiumOwnership.unknown;
      PremiumOwnership found = PremiumOwnership.notOwned;
      for (final PurchaseDetails purchase in purchases.where((purchase) => purchase.productID == premiumProductId)) {
        switch (purchase.status) {
          case PurchaseStatus.purchased || PurchaseStatus.restored:
            await _confirm(purchase);
            return PremiumOwnership.owned;
          case PurchaseStatus.pending:
            found = PremiumOwnership.pending;
          case PurchaseStatus.error || PurchaseStatus.canceled:
            break;
        }
      }
      return found;
    } catch (_) {
      return PremiumOwnership.unknown;
    }
  }

  /// Los detalles del producto, una vez por sesión, o `null` sin tienda o sin
  /// producto creado en Play Console.
  Future<ProductDetails?> _premium() async {
    if (_product case final ProductDetails product) return product;
    try {
      if (!await _iap.isAvailable()) return null;
      final ProductDetailsResponse response = await _iap.queryProductDetails({premiumProductId});
      if (response.error != null || response.productDetails.isEmpty) return null;
      return _product = response.productDetails.first;
    } catch (_) {
      return null;
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final PurchaseDetails purchase in purchases.where((purchase) => purchase.productID == premiumProductId)) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          _results.add(PurchaseResult.pending);
        case PurchaseStatus.purchased || PurchaseStatus.restored:
          await _confirm(purchase);
          _results.add(PurchaseResult.purchased);
        case PurchaseStatus.canceled:
          await _confirm(purchase);
          _results.add(PurchaseResult.canceled);
        case PurchaseStatus.error:
          await _confirm(purchase);
          _results.add(PurchaseResult.failed);
      }
    }
  }

  /// R9: Google Play pide cerrar cada compra que lo necesite.
  Future<void> _confirm(PurchaseDetails purchase) async {
    if (purchase.pendingCompletePurchase) await _iap.completePurchase(purchase);
  }

  Future<List<PurchaseDetails>?> _queryAndroidPastPurchases() async {
    final QueryPurchaseDetailsResponse response =
        await _iap.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>().queryPastPurchases();
    return response.error == null ? response.pastPurchases : null;
  }

  Future<void> dispose() async {
    await _subscription.cancel();
    await _results.close();
  }
}
