import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:toddler_logic/data/premium/fake_premium_store.dart';
import 'package:toddler_logic/data/premium/offline_premium_store.dart';
import 'package:toddler_logic/domain/entities/user_profile.dart';
import 'package:toddler_logic/domain/premium/premium_store.dart';
import 'package:toddler_logic/l10n/app_localizations.dart';
import 'package:toddler_logic/presentation/blocs/premium/premium_cubit.dart';
import 'package:toddler_logic/presentation/screens/parents_zone_screen.dart';
import 'package:toddler_logic/presentation/widgets/parents_premium_section.dart';

import '../l10n_test_support.dart';
import '../memory_game_test_support.dart';

/// HU-006, entrega 3: la sección «Premium» de la Zona de Padres.
void main() {
  setUpAll(registerMemoryGameFallbacks);
  final AppLocalizations l10n = lookupAppLocalizations(testLocale);

  late MockPersistenceRepository repository;
  late UserProfile profile;

  setUp(() {
    repository = MockPersistenceRepository();
    stubPersistenceRepository(repository);
    profile = const UserProfile(isPremium: false, isSoundEnabled: true);
    when(() => repository.readUserProfile()).thenAnswer((_) async => profile);
    when(() => repository.saveUserProfile(any())).thenAnswer((invocation) async {
      profile = invocation.positionalArguments.single as UserProfile;
    });
  });

  Future<(PremiumCubit, FakePremiumStore)> pumpPage(WidgetTester tester, {FakePremiumStore? store}) async {
    final FakePremiumStore fake = store ?? FakePremiumStore();
    final PremiumCubit cubit = PremiumCubit(repository: repository, store: fake);
    addTearDown(cubit.close);
    addTearDown(fake.dispose);
    await cubit.start();
    await pumpSettingPage(
      tester,
      BlocProvider<PremiumCubit>.value(value: cubit, child: const ParentsPremiumPage()),
      repository: repository,
    );
    await tester.pump();
    return (cubit, fake);
  }

  testWidgets('without Premium: what it includes, the Play price and the buy button (R3)', (tester) async {
    await pumpPage(tester);
    expect(find.text(l10n.premiumIntro), findsOneWidget);
    for (final String item in ParentsPremiumTexts.includes(l10n)) {
      expect(find.text(item), findsOneWidget);
    }
    expect(find.text(l10n.premiumKeepsProgress), findsOneWidget, reason: 'nothing won is lost');
    expect(find.text(l10n.premiumBuy(r'US$ 2.99')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('premium-restore')), findsOneWidget);
    expect(find.text(l10n.premiumPaymentNote), findsOneWidget);
  });

  testWidgets('the list names the real games and rounds of the app', (tester) async {
    final List<String> items = ParentsPremiumTexts.includes(l10n);
    expect(items.first, contains(l10n.countingGameTitle));
    expect(items.first, contains(l10n.roundGold));
    expect(items.first, contains(l10n.roundDiamond));
    expect(items[1], contains(l10n.shadowsGameTitle));
    expect(items[2], allOf(contains(l10n.oddOneOutTitle), contains(l10n.roundEmerald)));
    expect(items.last, contains(l10n.parentsZoneNoTimeTitle));
  });

  testWidgets('buying turns the page into «Premium is active»', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.byKey(const ValueKey<String>('premium-buy')));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('premium-active')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('premium-buy')), findsNothing);
    expect(profile.isPremium, isTrue);
  });

  testWidgets('a pending purchase says so instead of the button (R8)', (tester) async {
    await pumpPage(tester, store: FakePremiumStore(nextPurchase: PurchaseResult.pending));
    await tester.tap(find.byKey(const ValueKey<String>('premium-buy')));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('premium-pending')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('premium-buy')), findsNothing);
  });

  testWidgets('restore with nothing to restore gives a calm notice', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.byKey(const ValueKey<String>('premium-restore')));
    await tester.pump();
    expect(find.text(l10n.premiumNoticeNothing), findsOneWidget);
  });

  testWidgets('without Google Play: no price on the button and a notice when restoring', (tester) async {
    await pumpPage(tester, store: FakePremiumStore(priceText: null, ownershipResult: PremiumOwnership.unknown));
    expect(find.text(l10n.premiumBuyNoPrice), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('premium-restore')));
    await tester.pump();
    expect(find.text(l10n.premiumNoticeUnavailable), findsOneWidget);
  });

  testWidgets('a founder sees the thank-you, with nothing to buy or restore', (tester) async {
    profile = const UserProfile(isPremium: false, isSoundEnabled: true, founder: true);
    await pumpPage(tester);
    expect(find.byKey(const ValueKey<String>('premium-founder')), findsOneWidget);
    expect(find.text(l10n.premiumFounder), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('premium-buy')), findsNothing);
    expect(find.byKey(const ValueKey<String>('premium-restore')), findsNothing);
    expect(find.text(l10n.premiumPaymentNote), findsNothing);
  });

  testWidgets('with Premium, the page still says what it includes (its legend)', (tester) async {
    profile = const UserProfile(isPremium: false, isSoundEnabled: true, founder: true);
    await pumpPage(tester);
    expect(find.text(l10n.premiumIncludesTitle), findsOneWidget);
    for (final String item in ParentsPremiumTexts.includes(l10n)) {
      expect(find.text(item), findsOneWidget);
    }
    expect(find.text(l10n.premiumIntro), findsNothing, reason: 'no invitation to buy');
  });

  testWidgets('the founder legend says it only applies to this phone (es)', (tester) async {
    final AppLocalizations es = lookupAppLocalizations(const Locale('es'));
    expect(es.premiumFounder, allOf(contains('este teléfono'), contains('desinstalas'), contains('cambias de teléfono')));
  });

  test('row summary: price, active, founder and pending', () {
    expect(ParentsPremiumTexts.summary(l10n, const PremiumState(status: PremiumStatus.notOwned, price: r'US$ 2.99')),
        l10n.premiumSummaryFree(r'US$ 2.99'));
    expect(ParentsPremiumTexts.summary(l10n, const PremiumState(status: PremiumStatus.notOwned)),
        l10n.premiumSummaryFreeNoPrice);
    expect(
        ParentsPremiumTexts.summary(
            l10n, const PremiumState(status: PremiumStatus.owned, source: PremiumSource.purchase)),
        l10n.premiumSummaryOwned);
    expect(
        ParentsPremiumTexts.summary(
            l10n, const PremiumState(status: PremiumStatus.owned, source: PremiumSource.founder)),
        l10n.premiumSummaryFounder);
    expect(ParentsPremiumTexts.summary(l10n, const PremiumState(status: PremiumStatus.pending)),
        l10n.premiumSummaryPending);
  });

  group('the row in the Parents\' Zone', () {
    testWidgets('while everything is free, a founder sees the row and the page, without Google Play', (tester) async {
      profile = const UserProfile(isPremium: false, isSoundEnabled: true, founder: true);
      final PremiumCubit cubit = PremiumCubit(repository: repository, store: const OfflinePremiumStore());
      addTearDown(cubit.close);
      await cubit.start();
      await pumpSettingPage(
        tester,
        BlocProvider<PremiumCubit>.value(value: cubit, child: const ParentsZoneScreen()),
        repository: repository,
      );
      final Finder row = find.byKey(const ValueKey<String>('parents-row-premium'));
      await tester.scrollUntilVisible(row, 200);
      expect(find.descendant(of: row, matching: find.text(l10n.premiumSummaryFounder)), findsOneWidget);
      await tester.tap(row);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey<String>('premium-founder')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('premium-buy')), findsNothing);
    });

    testWidgets('without a Premium cubit (tests only) there is no Premium row', (tester) async {
      await pumpSettingPage(tester, const ParentsZoneScreen(), repository: repository);
      expect(find.byKey(const ValueKey<String>('parents-row-premium')), findsNothing);
    });

    testWidgets('with payments live, the row shows the price and opens the page', (tester) async {
      final FakePremiumStore store = FakePremiumStore();
      final PremiumCubit cubit = PremiumCubit(repository: repository, store: store);
      addTearDown(cubit.close);
      addTearDown(store.dispose);
      await cubit.start();
      await pumpSettingPage(
        tester,
        BlocProvider<PremiumCubit>.value(value: cubit, child: const ParentsZoneScreen()),
        repository: repository,
      );
      final Finder row = find.byKey(const ValueKey<String>('parents-row-premium'));
      await tester.scrollUntilVisible(row, 200);
      expect(find.descendant(of: row, matching: find.text(l10n.premiumSummaryFree(r'US$ 2.99'))), findsOneWidget);
      await tester.tap(row);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey<String>('parents-premium')), findsOneWidget);
    });
  });
}
