import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:toddler_logic/data/premium/fake_premium_store.dart';
import 'package:toddler_logic/domain/entities/parental_settings.dart';
import 'package:toddler_logic/domain/entities/user_profile.dart';
import 'package:toddler_logic/domain/premium/premium_store.dart';
import 'package:toddler_logic/domain/repositories/i_persistence_repository.dart';
import 'package:toddler_logic/presentation/blocs/premium/premium_cubit.dart';

/// Un repositorio que guarda de verdad el perfil y los ajustes, en memoria.
class _MemoryRepository extends Mock implements IPersistenceRepository {
  _MemoryRepository(this.profile, {this.settings = ParentalSettings.initial});

  UserProfile profile;
  ParentalSettings settings;

  @override
  Future<UserProfile?> readUserProfile() async => profile;

  @override
  Future<void> saveUserProfile(UserProfile userProfile) async => profile = userProfile;

  @override
  Future<ParentalSettings> readParentalSettings() async => settings;

  @override
  Future<ParentalSettings> updateParentalSettings(ParentalSettings Function(ParentalSettings current) update) async =>
      settings = update(settings);
}

/// HU-006, entrega 1: Premium con la tienda falsa.
void main() {
  const UserProfile free = UserProfile(isPremium: false, isSoundEnabled: true);

  Future<(PremiumCubit, _MemoryRepository, FakePremiumStore)> started(
    UserProfile profile, {
    PremiumOwnership ownership = PremiumOwnership.notOwned,
    String? price = r'US$ 2.99',
    ParentalSettings settings = ParentalSettings.initial,
  }) async {
    final _MemoryRepository repository = _MemoryRepository(profile, settings: settings);
    final FakePremiumStore store = FakePremiumStore(ownershipResult: ownership, priceText: price);
    final PremiumCubit cubit = PremiumCubit(repository: repository, store: store);
    addTearDown(cubit.close);
    addTearDown(store.dispose);
    await cubit.start();
    return (cubit, repository, store);
  }

  test('without the purchase: not owned, with the store price (R3)', () async {
    final (PremiumCubit cubit, _, _) = await started(free);
    expect(cubit.state.status, PremiumStatus.notOwned);
    expect(cubit.state.price, r'US$ 2.99');
  });

  test('buying: Premium at once, saved, and it says so (criterion 3)', () async {
    final (PremiumCubit cubit, _MemoryRepository repository, FakePremiumStore store) = await started(free);
    await cubit.buy();
    await pumpEventQueue();
    expect(store.buyCalls, 1);
    expect(cubit.state.status, PremiumStatus.owned);
    expect(cubit.state.source, PremiumSource.purchase);
    expect(cubit.state.busy, isFalse);
    expect(repository.profile.isPremium, isTrue);
  });

  test('cancelling the payment sheet changes nothing and shows no error (R12, criterion 4)', () async {
    final (PremiumCubit cubit, _MemoryRepository repository, FakePremiumStore store) = await started(free);
    store.nextPurchase = PurchaseResult.canceled;
    await cubit.buy();
    await pumpEventQueue();
    expect(cubit.state.status, PremiumStatus.notOwned);
    expect(cubit.state.notice, PremiumNotice.none);
    expect(cubit.state.busy, isFalse);
    expect(repository.profile.isPremium, isFalse);
  });

  test('a failure is a short notice; the section stays usable (R12)', () async {
    final (PremiumCubit cubit, _, FakePremiumStore store) = await started(free);
    store.nextPurchase = PurchaseResult.failed;
    await cubit.buy();
    await pumpEventQueue();
    expect(cubit.state.notice, PremiumNotice.failed);
    expect(cubit.state.busy, isFalse);
  });

  test('a pending purchase says so and turns into Premium when confirmed (R8, criterion 8)', () async {
    final (PremiumCubit cubit, _MemoryRepository repository, FakePremiumStore store) = await started(free);
    store.nextPurchase = PurchaseResult.pending;
    await cubit.buy();
    await pumpEventQueue();
    expect(cubit.state.status, PremiumStatus.pending);
    expect(repository.profile.isPremium, isFalse);
    store.confirmPending();
    await pumpEventQueue();
    expect(cubit.state.status, PremiumStatus.owned);
    expect(repository.profile.isPremium, isTrue);
  });

  test('a new phone with the same account gets Premium on start (R5, criterion 5)', () async {
    final (PremiumCubit cubit, _MemoryRepository repository, _) =
        await started(free, ownership: PremiumOwnership.owned);
    expect(cubit.state.status, PremiumStatus.owned);
    expect(repository.profile.isPremium, isTrue);
  });

  test('«Restore purchase» tells whether there was something to restore', () async {
    final (PremiumCubit cubit, _, FakePremiumStore store) = await started(free);
    await cubit.restore();
    expect(cubit.state.notice, PremiumNotice.nothingToRestore);
    store.ownershipResult = PremiumOwnership.owned;
    await cubit.restore();
    expect((cubit.state.status, cubit.state.notice), (PremiumStatus.owned, PremiumNotice.restored));
  });

  test('a refund turns Premium off and «Play without time» back to default (R7, criterion 6)', () async {
    final (PremiumCubit cubit, _MemoryRepository repository, _) = await started(
      const UserProfile(isPremium: true, isSoundEnabled: true),
      settings: ParentalSettings.initial.withTimerDisabled(true),
    );
    expect(cubit.state.status, PremiumStatus.notOwned);
    expect(repository.profile.isPremium, isFalse);
    expect(repository.settings.timerDisabled, isFalse);
  });

  test('offline, the saved state is used (R6, criterion 7)', () async {
    final (PremiumCubit cubit, _MemoryRepository repository, _) = await started(
      const UserProfile(isPremium: true, isSoundEnabled: true),
      ownership: PremiumOwnership.unknown,
      price: null,
    );
    expect(cubit.state.status, PremiumStatus.owned);
    expect(cubit.state.price, isNull);
    expect(repository.profile.isPremium, isTrue);
    await cubit.restore();
    expect(cubit.state.notice, PremiumNotice.unavailable);
  });

  group('founders (2026-12-01)', () {
    const UserProfile founder = UserProfile(isPremium: false, isSoundEnabled: true, founder: true);

    test('someone who used the app before payments has Premium without buying', () async {
      final (PremiumCubit cubit, _, FakePremiumStore store) = await started(founder);
      expect(cubit.state.status, PremiumStatus.owned);
      expect(cubit.state.source, PremiumSource.founder);
      await cubit.buy();
      expect(store.buyCalls, 0, reason: 'nothing to buy');
    });

    test('the store never takes it away, and their settings stay', () async {
      final (PremiumCubit cubit, _MemoryRepository repository, _) = await started(
        founder,
        settings: ParentalSettings.initial.withTimerDisabled(true),
      );
      expect(cubit.state.isPremium, isTrue);
      expect(repository.settings.timerDisabled, isTrue);
      expect(repository.profile.hasPremium, isTrue);
    });
  });
}
