import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toddler_logic/brand/brand_assets.dart';
import 'package:toddler_logic/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';
import 'package:toddler_logic/main.dart';
import 'package:toddler_logic/presentation/screens/main_menu_screen.dart';
import 'package:toddler_logic/presentation/theme/app_palette.dart';
import 'package:toddler_logic/presentation/widgets/game_icon.dart';
import 'package:toddler_logic/presentation/widgets/liquid_gold.dart';

import '../l10n_test_support.dart';
import '../memory_game_test_support.dart';
import 'package:toddler_logic/domain/progress/game_progress.dart';
import 'package:toddler_logic/domain/entities/user_profile.dart';
import 'package:toddler_logic/domain/news/discovery.dart';
import 'package:toddler_logic/domain/settings/game_difficulty.dart';
import 'package:toddler_logic/domain/progress/level_record.dart';

/// HU-013, criterios 3 a 5: logo en el menú, icono en el botón y en la cabecera
/// del juego, todos ignorados por el lector de pantalla.
void main() {
  setUpAll(registerMemoryGameFallbacks);
  final AppLocalizations l10n = lookupAppLocalizations(testLocale);

  Future<void> pumpApp(WidgetTester tester) async {
    final repository = MockPersistenceRepository();
    stubPersistenceRepository(repository);
    await tester.pumpWidget(ToddlerLogicApp(repository: repository, locale: testLocale));
    await tester.pump();
  }

  // Visto en el emulador de 360 × 640 dp (2026-11-30): con tarjetas de 84 dp,
  // «Opposites» se partía en «Opposite / s».
  testWidgets('on a small phone no game name is cut in the middle of a word', (tester) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final repository = MockPersistenceRepository();
    stubPersistenceRepository(repository);
    await tester.pumpWidget(ToddlerLogicApp(repository: repository, locale: const Locale('en')));
    await tester.pump();
    final AppLocalizations en = lookupAppLocalizations(const Locale('en'));
    for (final String title in [en.oppositesGameTitle, en.shadowsGameTitle, en.sortingGameTitle]) {
      final Finder text = find.text(title);
      await tester.ensureVisible(text);
      final Text widget = tester.widget<Text>(text);
      final double line = widget.style!.fontSize! * widget.style!.height!;
      expect(tester.getSize(text).height, lessThan(line * 1.5), reason: '«$title» in one line');
    }
  });

  testWidgets('the menu shows the logo above the title and the game icon in the button', (tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pumpApp(tester);

    final Finder logo = find.byKey(const ValueKey<String>('menu-logo'));
    expect((tester.widget<Image>(logo).image as AssetImage).assetName, BrandAssets.logo);
    expect(tester.getBottomLeft(logo).dy, lessThanOrEqualTo(tester.getTopLeft(find.text(l10n.appTitle)).dy));
    expect(tester.widget<Image>(logo).excludeFromSemantics, isTrue);

    final Finder icon = find.byKey(const ValueKey<String>('menu-memory-icon'));
    expect(icon, findsOneWidget);
    // HU-023: el icono grande, encima del nombre del juego.
    expect(tester.getCenter(icon).dy, lessThan(tester.getCenter(find.text(l10n.menuMemoryTitle)).dy));
    // El botón se sigue anunciando solo con su texto.
    expect(find.bySemanticsLabel(RegExp(l10n.menuMemoryTitle)), findsWidgets);
    semantics.dispose();
  });

  testWidgets('the Memory button fills with liquid gold and announces it (HU-002 R6, R16)', (tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    final repository = MockPersistenceRepository();
    stubPersistenceRepository(repository);
    // Con las ocho rondas (HU-051) el dorado cubre 96 estrellas: 9 son el 9 %.
    when(() => repository.readGameProgress(GameId.memory)).thenAnswer(
      (_) async => progressAt(
        2,
        records: {
          for (var level = 2; level <= 4; level++)
            RoundLevel(GameDifficulty.gold, level): LevelRecord(bestStars: 3, achievedAt: DateTime(2026)),
        },
      ),
    );
    await tester.pumpWidget(ToddlerLogicApp(repository: repository, locale: testLocale));
    await tester.pump();

    final LiquidGold gold = tester.widget<LiquidGold>(find.byType(LiquidGold).first);
    expect(gold.fraction, closeTo(9 / 96, 1e-9));
    expect(find.bySemanticsLabel(RegExp(l10n.menuMemoryTitle)), findsWidgets);
    final String expected = l10n.menuGameGoldSemantics(9, 9, 96);
    expect(find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.value == expected),
        findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the memory game header shows the game icon instead of the placeholder', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text(l10n.menuMemoryTitle));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byKey(const ValueKey<String>('memory-game-icon')), findsOneWidget);
    expect(find.byType(GameIcon), findsWidgets);
    expect(find.byIcon(Icons.child_care_rounded), findsNothing);
  });

  testWidgets('opening a game from the menu counts the visit, for HU-041 (P1)', (tester) async {
    final repository = MockPersistenceRepository();
    stubPersistenceRepository(repository);
    final UserProfile before = UserProfile(isPremium: false, isSoundEnabled: true, discovery: Discovery());
    when(() => repository.readUserProfile()).thenAnswer((_) async => before);
    await tester.pumpWidget(ToddlerLogicApp(repository: repository, locale: testLocale));
    await tester.pump();
    await tester.tap(find.text(l10n.shadowsGameTitle));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    final UserProfile saved = verify(() => repository.saveUserProfile(captureAny())).captured.last as UserProfile;
    expect(saved.discovered.opensOf(GameId.shadows), 1);
    expect(saved.discovered.opensOf(GameId.memory), 0);
  });

  testWidgets('a new game is marked «New» until opened three times (HU-041, HU-023 R7)', (tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    final repository = MockPersistenceRepository();
    stubPersistenceRepository(repository);
    when(() => repository.readUserProfile())
        .thenAnswer((_) async => UserProfile(isPremium: false, isSoundEnabled: true, discovery: Discovery.beforeNews()));
    await tester.pumpWidget(ToddlerLogicApp(repository: repository, locale: testLocale));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('menu-vehicles-new')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('menu-memory-new')), findsNothing);
    expect(find.bySemanticsLabel(RegExp('${l10n.vehiclesGameTitle}, ${l10n.newBadge}')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('«Clasificar» is the fifth card: cream with a thick coral border, teal title and «New» (HU-027 P7)',
      (tester) async {
    final repository = MockPersistenceRepository();
    stubPersistenceRepository(repository);
    when(() => repository.readUserProfile())
        .thenAnswer((_) async => UserProfile(isPremium: false, isSoundEnabled: true, discovery: Discovery.beforeNews()));
    await tester.pumpWidget(ToddlerLogicApp(repository: repository, locale: testLocale));
    await tester.pump();
    await tester.pump();
    final Finder card = find.byKey(const ValueKey<String>('menu-sorting'));
    await tester.ensureVisible(card);
    final Material material = tester.widget<Material>(card);
    expect(material.color, AppPalette.warmCream);
    final RoundedRectangleBorder shape = material.shape! as RoundedRectangleBorder;
    expect(shape.side.color, AppPalette.softCoral);
    expect(shape.side.width, greaterThanOrEqualTo(3));
    expect(tester.widget<Text>(find.descendant(of: card, matching: find.text(l10n.sortingGameTitle))).style!.color,
        AppPalette.deepTeal);
    expect(find.byKey(const ValueKey<String>('menu-sorting-icon')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('menu-sorting-new')), findsOneWidget);
  });

  testWidgets('during its edition the game card wears a tree, without text (HU-023 R8)', (tester) async {
    final repository = MockPersistenceRepository();
    stubPersistenceRepository(repository);
    MainMenuScreen.clock = () => DateTime(2026, 12, 1);
    addTearDown(() => MainMenuScreen.clock = DateTime.now);
    await tester.pumpWidget(ToddlerLogicApp(repository: repository, locale: testLocale));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('menu-vehicles-festive')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('menu-memory-festive')), findsNothing);

    MainMenuScreen.clock = () => DateTime(2027, 3, 1);
    await tester.pumpWidget(ToddlerLogicApp(key: UniqueKey(), repository: repository, locale: testLocale));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('menu-vehicles-festive')), findsNothing);
  });

  testWidgets('a game opens even if counting the visit fails', (tester) async {
    final repository = MockPersistenceRepository();
    stubPersistenceRepository(repository);
    when(() => repository.saveUserProfile(any())).thenThrow(StateError('disk'));
    await tester.pumpWidget(ToddlerLogicApp(repository: repository, locale: testLocale));
    await tester.pump();
    await tester.tap(find.text(l10n.oddOneOutTitle));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey<String>('odd-one-out-game-icon')), findsOneWidget);
  });
}
