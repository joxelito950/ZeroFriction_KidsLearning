import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toddler_logic/data/premium/fake_premium_store.dart';
import 'package:toddler_logic/domain/premium/premium_store.dart';
import 'package:toddler_logic/main.dart';
import 'package:toddler_logic/presentation/blocs/premium/premium_cubit.dart';
import 'package:toddler_logic/presentation/screens/main_menu_screen.dart';

import 'l10n_test_support.dart';
import 'memory_game_test_support.dart';

/// HU-006, entrega 2: Premium en la raíz de la app.
void main() {
  setUpAll(registerMemoryGameFallbacks);

  Future<BuildContext> pumpApp(WidgetTester tester, {IPremiumStore? store}) async {
    final MockPersistenceRepository repository = MockPersistenceRepository();
    stubPersistenceRepository(repository);
    await tester.pumpWidget(ToddlerLogicApp(repository: repository, locale: testLocale, premiumStore: store));
    await tester.pump();
    return tester.element(find.byType(MainMenuScreen));
  }

  testWidgets('while everything is free there is no store: no Premium cubit, no Google Play', (tester) async {
    final BuildContext context = await pumpApp(tester);
    expect(context.read<PremiumCubit?>(), isNull);
  });

  testWidgets('with payments live, Premium starts with the app and asks the store', (tester) async {
    final FakePremiumStore store = FakePremiumStore(ownershipResult: PremiumOwnership.owned);
    addTearDown(store.dispose);
    final BuildContext context = await pumpApp(tester, store: store);
    await tester.pump();
    expect(context.read<PremiumCubit>().state.status, PremiumStatus.owned);
  });
}
