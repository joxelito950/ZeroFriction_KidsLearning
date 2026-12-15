import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:toddler_logic/data/premium/fake_premium_store.dart';
import 'package:toddler_logic/data/premium/offline_premium_store.dart';
import 'package:toddler_logic/domain/entities/user_profile.dart';
import 'package:toddler_logic/domain/premium/premium_store.dart';
import 'package:toddler_logic/main.dart';
import 'package:toddler_logic/presentation/blocs/premium/premium_cubit.dart';
import 'package:toddler_logic/presentation/screens/main_menu_screen.dart';

import 'l10n_test_support.dart';
import 'memory_game_test_support.dart';

/// HU-006, entrega 2: Premium en la raíz de la app.
void main() {
  setUpAll(registerMemoryGameFallbacks);

  Future<BuildContext> pumpApp(WidgetTester tester, {IPremiumStore? store, UserProfile? profile}) async {
    final MockPersistenceRepository repository = MockPersistenceRepository();
    stubPersistenceRepository(repository);
    if (profile != null) when(() => repository.readUserProfile()).thenAnswer((_) async => profile);
    await tester.pumpWidget(ToddlerLogicApp(repository: repository, locale: testLocale, premiumStore: store));
    await tester.pump();
    return tester.element(find.byType(MainMenuScreen));
  }

  testWidgets('without a store (tests only) there is no Premium cubit', (tester) async {
    final BuildContext context = await pumpApp(tester);
    expect(context.read<PremiumCubit?>(), isNull);
  });

  testWidgets('while everything is free, the offline store makes a founder Premium without Google Play',
      (tester) async {
    final BuildContext context = await pumpApp(
      tester,
      store: const OfflinePremiumStore(),
      // Lo que Hive devuelve de un perfil guardado mientras todo es gratis.
      profile: const UserProfile(isPremium: false, isSoundEnabled: true, founder: true),
    );
    await tester.pump();
    final PremiumState state = context.read<PremiumCubit>().state;
    expect(state.status, PremiumStatus.owned);
    expect(state.source, PremiumSource.founder);
    expect(state.price, isNull);
  });

  testWidgets('with payments live, Premium starts with the app and asks the store', (tester) async {
    final FakePremiumStore store = FakePremiumStore(ownershipResult: PremiumOwnership.owned);
    addTearDown(store.dispose);
    final BuildContext context = await pumpApp(tester, store: store);
    await tester.pump();
    expect(context.read<PremiumCubit>().state.status, PremiumStatus.owned);
  });
}
