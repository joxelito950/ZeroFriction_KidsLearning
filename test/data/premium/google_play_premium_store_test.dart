import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:mocktail/mocktail.dart';
import 'package:toddler_logic/data/premium/google_play_premium_store.dart';
import 'package:toddler_logic/domain/premium/premium_store.dart';

class _MockInAppPurchase extends Mock implements InAppPurchase {}

class _FakePurchaseParam extends Fake implements PurchaseParam {}

PurchaseDetails _purchase(PurchaseStatus status, {String product = premiumProductId, bool toComplete = false}) =>
    PurchaseDetails(
      productID: product,
      verificationData: PurchaseVerificationData(localVerificationData: '', serverVerificationData: '', source: ''),
      transactionDate: '0',
      status: status,
    )..pendingCompletePurchase = toComplete;

final ProductDetails _product = ProductDetails(
  id: premiumProductId,
  title: 'Premium',
  description: 'Premium',
  price: r'US$ 2.99',
  rawPrice: 2.99,
  currencyCode: 'USD',
);

/// HU-006, entrega 2: la tienda de Google Play sobre `in_app_purchase`.
void main() {
  setUpAll(() {
    registerFallbackValue(_FakePurchaseParam());
    registerFallbackValue(_purchase(PurchaseStatus.purchased));
  });

  late _MockInAppPurchase iap;
  late StreamController<List<PurchaseDetails>> stream;
  List<PurchaseDetails>? past;

  GooglePlayPremiumStore store() {
    final GooglePlayPremiumStore store = GooglePlayPremiumStore(inAppPurchase: iap, pastPurchases: () async => past);
    addTearDown(store.dispose);
    return store;
  }

  setUp(() {
    iap = _MockInAppPurchase();
    stream = StreamController<List<PurchaseDetails>>.broadcast();
    addTearDown(stream.close);
    past = const [];
    when(() => iap.purchaseStream).thenAnswer((_) => stream.stream);
    when(() => iap.isAvailable()).thenAnswer((_) async => true);
    when(() => iap.queryProductDetails(any()))
        .thenAnswer((_) async => ProductDetailsResponse(productDetails: [_product], notFoundIDs: const []));
    when(() => iap.buyNonConsumable(purchaseParam: any(named: 'purchaseParam'))).thenAnswer((_) async => true);
    when(() => iap.completePurchase(any())).thenAnswer((_) async {});
  });

  test('the price comes from Google Play, in the phone currency (R3)', () async {
    expect(await store().price(), r'US$ 2.99');
  });

  test('no price without Google Play or without the product in Play Console', () async {
    when(() => iap.queryProductDetails(any()))
        .thenAnswer((_) async => ProductDetailsResponse(productDetails: const [], notFoundIDs: [premiumProductId]));
    expect(await store().price(), isNull);
    when(() => iap.isAvailable()).thenAnswer((_) async => false);
    expect(await store().price(), isNull);
  });

  test('buying opens the one-time payment for the premium product (R1)', () async {
    await store().buy();
    final PurchaseParam param = verify(() => iap.buyNonConsumable(purchaseParam: captureAny(named: 'purchaseParam')))
        .captured
        .single as PurchaseParam;
    expect(param.productDetails.id, premiumProductId);
  });

  test('buying without the product is a failure, not a crash', () async {
    when(() => iap.isAvailable()).thenAnswer((_) async => false);
    final GooglePlayPremiumStore premium = store();
    final Future<PurchaseResult> result = premium.results.first;
    await premium.buy();
    expect(await result, PurchaseResult.failed);
    verifyNever(() => iap.buyNonConsumable(purchaseParam: any(named: 'purchaseParam')));
  });

  test('every purchase is confirmed (acknowledge, R9) and reported', () async {
    final GooglePlayPremiumStore premium = store();
    final List<PurchaseResult> results = [];
    premium.results.listen(results.add);
    stream.add([_purchase(PurchaseStatus.purchased, toComplete: true)]);
    stream.add([_purchase(PurchaseStatus.pending)]);
    stream.add([_purchase(PurchaseStatus.canceled)]);
    stream.add([_purchase(PurchaseStatus.error, toComplete: true)]);
    stream.add([_purchase(PurchaseStatus.purchased, product: 'another')]);
    await pumpEventQueue();
    expect(results, [PurchaseResult.purchased, PurchaseResult.pending, PurchaseResult.canceled, PurchaseResult.failed]);
    verify(() => iap.completePurchase(any())).called(2);
  });

  test('ownership: owned (and confirmed), pending, not owned, or unknown offline (R5–R8)', () async {
    past = [_purchase(PurchaseStatus.purchased, toComplete: true)];
    expect(await store().ownership(), PremiumOwnership.owned);
    verify(() => iap.completePurchase(any())).called(1);

    past = [_purchase(PurchaseStatus.pending)];
    expect(await store().ownership(), PremiumOwnership.pending);

    past = const [];
    expect(await store().ownership(), PremiumOwnership.notOwned, reason: 'never bought, or refunded');

    past = null;
    expect(await store().ownership(), PremiumOwnership.unknown, reason: 'Google Play did not answer');

    past = const [];
    when(() => iap.isAvailable()).thenAnswer((_) async => false);
    expect(await store().ownership(), PremiumOwnership.unknown);

    when(() => iap.isAvailable()).thenThrow(Exception('billing'));
    expect(await store().ownership(), PremiumOwnership.unknown);
  });
}
