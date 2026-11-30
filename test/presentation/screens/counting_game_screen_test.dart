import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:toddler_logic/domain/entities/user_profile.dart';
import 'package:toddler_logic/domain/counting/counting_catalog.dart';
import 'package:toddler_logic/domain/pairs/pair_board.dart';
import 'package:toddler_logic/domain/progress/game_progress.dart';
import 'package:toddler_logic/domain/repositories/i_persistence_repository.dart';
import 'package:toddler_logic/domain/settings/game_difficulty.dart';
import 'package:toddler_logic/l10n/app_localizations.dart';
import 'package:toddler_logic/presentation/blocs/counting_game/counting_game_cubit.dart';
import 'package:toddler_logic/presentation/blocs/counting_game/counting_game_state.dart';
import 'package:toddler_logic/presentation/screens/counting_game_screen.dart';
import 'package:toddler_logic/presentation/widgets/gesture_hint.dart';
import 'package:toddler_logic/presentation/widgets/memory_time_bar.dart';
import 'package:toddler_logic/presentation/widgets/count_card.dart';
import 'package:toddler_logic/presentation/widgets/pair_board_view.dart';

import '../l10n_test_support.dart';
import '../memory_game_test_support.dart';

class _Launcher extends StatelessWidget {
  const _Launcher();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => CountingGameScreen(random: Random(7))),
            ),
            child: const Text('launcher'),
          ),
        ),
      );
}

/// HU-026: la pantalla de «¿Cuántos hay?».
void main() {
  setUpAll(registerMemoryGameFallbacks);

  late MockPersistenceRepository repository;

  setUp(() {
    repository = MockPersistenceRepository();
    stubPersistenceRepository(repository);
  });

  const Size portrait = Size(411, 914);
  const Size landscape = Size(914, 411);

  Future<void> pumpScreen(
    WidgetTester tester, {
    int level = 2,
    GameDifficulty round = GameDifficulty.bronze,
    Size size = portrait,
    Locale locale = testLocale,
    bool premium = false,
  }) async {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    when(() => repository.readGameProgress(GameId.counting)).thenAnswer((_) async => progressAt(level, round: round));
    if (premium) {
      when(() => repository.readUserProfile())
          .thenAnswer((_) async => const UserProfile(isPremium: true, isSoundEnabled: true));
    }
    await tester.pumpWidget(
      RepositoryProvider<IPersistenceRepository>.value(
        value: repository,
        child: localizedApp(locale: locale, home: const _Launcher()),
      ),
    );
    await tester.tap(find.text('launcher'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  CountingGameCubit cubitOf(WidgetTester tester) =>
      tester.element(find.byType(PairBoardView<CountGroup>)).read<CountingGameCubit>();
  CountingGameState stateOf(WidgetTester tester) => cubitOf(tester).state;
  Finder cardFinder(String id) => find.byKey(ValueKey<String>('counting-card-$id'));

  Future<void> tapCard(WidgetTester tester, String id) async {
    await tester.tap(cardFinder(id));
    await tester.pump();
  }

  /// Una carta, su pareja y una carta de otra pareja.
  (String, String, String) cardsOf(CountingGameState state) {
    final PairBoard<CountGroup> board = state.board!;
    final PairCard<CountGroup> first = board.cards.first;
    final String partner = board.partnerOf(first.id)!;
    final String wrong = board.cards.firstWhere((card) => card.id != partner && card.id != first.id).id;
    return (first.id, partner, wrong);
  }

  Future<void> solve(WidgetTester tester) async {
    final PairBoard<CountGroup> board = stateOf(tester).board!;
    for (final PairCard<CountGroup> card in board.cards.where((card) => card.id.endsWith('-a'))) {
      await tapCard(tester, card.id);
      await tapCard(tester, board.partnerOf(card.id)!);
    }
    await tester.pump(PairBoardView.joinDuration);
  }

  testWidgets('bronze: title, icon, the same object on every card and no time', (tester) async {
    await pumpScreen(tester);
    expect(find.text('¿Cuántos hay?'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('counting-game-icon')), findsOneWidget);
    final CountingGameState state = stateOf(tester);
    expect(state.board!.cards, hasLength(4));
    expect(state.board!.cards.map((card) => card.content.objects.first).toSet(), hasLength(1));
    expect(state.timeLimit, isNull, reason: 'no time in bronze');
  });

  testWidgets('tap a card and the one with as many: they join; another is a fail and a move', (tester) async {
    await pumpScreen(tester, level: 3);
    final (String first, String partner, String wrong) = cardsOf(stateOf(tester));

    await tapCard(tester, first);
    expect(stateOf(tester).play.selected, first);
    await tapCard(tester, wrong);
    expect((stateOf(tester).fails, stateOf(tester).moves, stateOf(tester).play.selected), (1, 1, null));
    await tester.pump(PairBoardView.shakeDuration);

    await tapCard(tester, partner);
    await tapCard(tester, first);
    expect(stateOf(tester).play.matched, {first, partner});
    expect(stateOf(tester).moves, 2);
    await tester.pump(PairBoardView.joinDuration + CountCard.flashStep * 6);
  });

  testWidgets('in bronze the joined objects light up one by one; from silver, not (P5)', (tester) async {
    Future<void> joinAndLook(int expectedFlashes) async {
      final (String first, String partner, _) = cardsOf(stateOf(tester));
      await tapCard(tester, first);
      await tapCard(tester, partner);
      await tester.pump(CountCard.flashStep ~/ 2);
      final Iterable<DecoratedBox> glowing = tester
          .widgetList<DecoratedBox>(find.descendant(of: cardFinder(first), matching: find.byType(DecoratedBox)))
          .where(
              (box) => ((box.decoration as BoxDecoration).boxShadow ?? const []).any((shadow) => shadow.color.a > 0.5));
      expect(glowing.length, expectedFlashes);
      await tester.pump(PairBoardView.joinDuration + CountCard.flashStep * 6);
    }

    await pumpScreen(tester, level: 3);
    await joinAndLook(1);
  });

  testWidgets('no glow from silver on', (tester) async {
    await pumpScreen(tester, level: 3, round: GameDifficulty.silver);
    final (String first, String partner, _) = cardsOf(stateOf(tester));
    await tapCard(tester, first);
    await tapCard(tester, partner);
    await tester.pump(CountCard.flashStep ~/ 2);
    final Iterable<DecoratedBox> glowing = tester
        .widgetList<DecoratedBox>(find.descendant(of: cardFinder(first), matching: find.byType(DecoratedBox)))
        .where(
            (box) => ((box.decoration as BoxDecoration).boxShadow ?? const []).any((shadow) => shadow.color.a > 0.5));
    expect(glowing, isEmpty);
    await tester.pump(PairBoardView.joinDuration);
  });

  testWidgets('a completed board celebrates with its stars and deals the next level', (tester) async {
    await pumpScreen(tester, level: 2);
    await solve(tester);
    await tester.pump(CountingGameCubit.lastJoinDelay);
    expect(stateOf(tester).phase, CountingPhase.celebrating);
    expect(stateOf(tester).stars, 3);
    await tester.pump(CountingGameCubit.celebrationDuration);
    await tester.pump(const Duration(milliseconds: 500));
    expect(stateOf(tester).level, 3);
    expect(stateOf(tester).board!.pairs, 3);
  });

  testWidgets('the tutorial (level 1) ends with the invitation, without stars', (tester) async {
    await pumpScreen(tester, level: 1);
    await solve(tester);
    await tester.pump(CountingGameCubit.lastJoinDelay);
    expect(stateOf(tester).phase, CountingPhase.inviting);
    await tester.pump(CountingGameCubit.invitationDuration);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('the guide hand in bronze, touching a card and then the one with as many', (tester) async {
    await pumpScreen(tester, level: 3);
    expect(tester.widget<GestureHint>(find.byType(GestureHint)).enabled, isTrue);
    expect(tester.widget<GestureHint>(find.byType(GestureHint)).gesture, HintGesture.tapThenTap);
  });

  testWidgets('from gold: no guide hand, and time that can run out', (tester) async {
    await pumpScreen(tester, level: 3, round: GameDifficulty.gold, premium: true);
    expect(tester.widget<GestureHint>(find.byType(GestureHint)).enabled, isFalse);
    final CountingGameState state = stateOf(tester);
    expect(state.timeLimit, const Duration(seconds: 3 * 12));
    await tapCard(tester, cardsOf(state).$1);
    expect(find.byType(MemoryTimeBar), findsOneWidget);
    await tester.pump(state.timeLimit! + CountingGameCubit.tick * 2);
    expect(stateOf(tester).phase, CountingPhase.timeUp);
    await tester.pump(CountingGameCubit.timeUpDuration);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('without Premium, gold plays silver (8)', (tester) async {
    await pumpScreen(tester, level: 5, round: GameDifficulty.gold);
    expect(stateOf(tester).gameRound, GameDifficulty.silver);
  });

  testWidgets('the screen reader says how many and what, and the matched ones', (tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pumpScreen(tester);
    final (String first, String partner, _) = cardsOf(stateOf(tester));
    final AppLocalizations l10n = lookupAppLocalizations(testLocale);
    final String name = CountCard.describe(l10n, stateOf(tester).board!.card(first).content);
    expect(name, anyOf(startsWith('1 '), startsWith('3 ')));
    expect(find.bySemanticsLabel(name), findsWidgets);
    await tapCard(tester, first);
    await tapCard(tester, partner);
    await tester.pump(PairBoardView.joinDuration + CountCard.flashStep * 6);
    expect(find.bySemanticsLabel(l10n.countingMatchedSemantics(name)), findsNWidgets(2));
    semantics.dispose();
  });

  test('a mixed card is read as its two groups', () {
    final AppLocalizations l10n = lookupAppLocalizations(testLocale);
    expect(
      CountCard.describe(l10n, const CountGroup(objects: [CountObject.apple, CountObject.fish, CountObject.apple])),
      '2 manzanas y 1 pez',
    );
  });

  for (final Size size in [portrait, landscape]) {
    testWidgets(
        'level 8 (10 cards) fits on the compact phone with objects of at least 28 dp, '
        '${size.width > size.height ? 'landscape' : 'portrait'} (3.4)', (tester) async {
      await pumpScreen(tester, level: 8, round: GameDifficulty.diamond, size: size, premium: true);
      final PairBoard<CountGroup> board = stateOf(tester).board!;
      expect(board.cards, hasLength(10));
      final Rect screen = Offset.zero & size;
      for (final PairCard<CountGroup> card in board.cards) {
        final Rect rect = tester.getRect(cardFinder(card.id));
        expect(screen.contains(rect.topLeft) && screen.contains(rect.bottomRight), isTrue);
        for (var index = 0; index < card.content.quantity; index++) {
          final Rect object = tester.getRect(
              find.descendant(of: cardFinder(card.id), matching: find.byKey(ValueKey<String>('count-object-$index'))));
          expect(object.shortestSide, greaterThanOrEqualTo(28), reason: 'objects of at least 28 dp (3.4)');
          expect(rect.contains(object.topLeft) && rect.contains(object.bottomRight), isTrue, reason: 'inside its card');
        }
      }
    });
  }
}
