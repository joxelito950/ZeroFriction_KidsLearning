import 'package:flutter_test/flutter_test.dart';
import 'package:toddler_logic/data/premium/offline_premium_store.dart';
import 'package:toddler_logic/domain/premium/premium_store.dart';

/// Mientras todo es gratis (D-040) la app no habla con Google Play.
void main() {
  const OfflinePremiumStore store = OfflinePremiumStore();

  test('no price and no answer from a store', () async {
    expect(await store.price(), isNull);
    expect(await store.ownership(), PremiumOwnership.unknown);
    expect(await store.results.isEmpty, isTrue);
  });

  test('there is nothing to buy', () {
    expect(store.buy(), throwsUnsupportedError);
  });
}
