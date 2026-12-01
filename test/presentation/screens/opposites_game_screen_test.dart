import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:toddler_logic/domain/entities/user_profile.dart';
import 'package:toddler_logic/domain/opposites/opposite_catalog.dart';
import 'package:toddler_logic/domain/pairs/pair_board.dart';
import 'package:toddler_logic/domain/progress/game_progress.dart';
import 'package:toddler_logic/domain/repositories/i_persistence_repository.dart';
import 'package:toddler_logic/domain/settings/access_policy.dart';
import 'package:toddler_logic/domain/settings/game_difficulty.dart';
import 'package:toddler_logic/l10n/app_localizations.dart';
import 'package:toddler_logic/presentation/blocs/opposites_game/opposites_game_cubit.dart';
import 'package:toddler_logic/presentation/blocs/opposites_game/opposites_game_state.dart';
import 'package:toddler_logic/presentation/screens/opposites_game_screen.dart';
import 'package:toddler_logic/presentation/widgets/gesture_hint.dart';
import 'package:toddler_logic/presentation/widgets/memory_time_bar.dart';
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
              MaterialPageRoute<void>(builder: (_) => OppositesGameScreen(random: Random(7))),
            ),
            child: const Text('launcher'),
          ),
        ),
      );
}

/// HU-036, entrega 2: la pantalla de «Opuestos».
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
    when(() => repository.readGameProgress(GameId.opposites)).thenAnswer((_) async => progressAt(level, round: round));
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

  OppositesGameCubit cubitOf(WidgetTester tester) =>
      tester.element(find.byType(PairBoardView<OppositeCard>)).read<OppositesGameCubit>();
  OppositesGameState stateOf(WidgetTester tester) => cubitOf(tester).state;
  Finder cardFinder(String id) => find.byKey(ValueKey<String>('opposites-card-$id'));

  Future<void> tapCard(WidgetTester tester, String id) async {
    await tester.tap(cardFinder(id));
    await tester.pump();
  }

  /// Una carta con pareja y la carta de otra pareja del otro lado.
  (String, String, String) cardsOf(OppositesGameState state) {
    final PairBoard<OppositeCard> board = state.board!;
    final PairCard<OppositeCard> first = board.cards.firstWhere((card) => !card.unpaired && card.side == 0);
    final String partner = board.partnerOf(first.id)!;
    final String wrong = board.cards
        .firstWhere((card) => card.id != partner && card.id != first.id && !board.sameSide(first.id, card.id))
        .id;
    return (first.id, partner, wrong);
  }

  Future<void> solve(WidgetTester tester) async {
    final PairBoard<OppositeCard> board = stateOf(tester).board!;
    for (final PairCard<OppositeCard> card in board.cards.where((card) => card.id.endsWith('-a'))) {
      await tapCard(tester, card.id);
      await tapCard(tester, board.partnerOf(card.id)!);
    }
    await tester.pump(PairBoardView.joinDuration);
  }

  testWidgets('bronze: title, icon and the cards in two columns, the pair on the other side', (tester) async {
    await pumpScreen(tester);
    expect(find.text('Opuestos'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('opposites-game-icon')), findsOneWidget);
    final OppositesGameState state = stateOf(tester);
    expect(state.board!.layout, PairLayout.columns);
    expect(state.board!.cards, hasLength(4));
    expect(state.timeLimit, isNull, reason: 'no time in bronze');
    final (String first, String partner, _) = cardsOf(state);
    expect(tester.getCenter(cardFinder(first)).dx, lessThan(tester.getCenter(cardFinder(partner)).dx));
  });

  testWidgets('tap a card and its opposite: they join; a wrong one is a fail and a move', (tester) async {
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
    await tester.pump(PairBoardView.joinDuration);
  });

  testWidgets('a completed board celebrates with its stars and deals the next level', (tester) async {
    await pumpScreen(tester, level: 2);
    await solve(tester);
    await tester.pump(OppositesGameCubit.lastJoinDelay);
    expect(stateOf(tester).phase, OppositesPhase.celebrating);
    expect(stateOf(tester).stars, 3);
    await tester.pump(OppositesGameCubit.celebrationDuration);
    await tester.pump(const Duration(milliseconds: 500));
    expect(stateOf(tester).level, 3);
    expect(stateOf(tester).board!.pairs, 3);
  });

  testWidgets('the tutorial (level 1) ends with the invitation, without stars', (tester) async {
    await pumpScreen(tester, level: 1);
    await solve(tester);
    await tester.pump(OppositesGameCubit.lastJoinDelay);
    expect(stateOf(tester).phase, OppositesPhase.inviting);
    await tester.pump(OppositesGameCubit.invitationDuration);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('the guide hand in bronze, touching a card and then its opposite', (tester) async {
    await pumpScreen(tester, level: 3);
    expect(tester.widget<GestureHint>(find.byType(GestureHint)).enabled, isTrue);
    expect(tester.widget<GestureHint>(find.byType(GestureHint)).gesture, HintGesture.tapThenTap);
  });

  testWidgets('from gold: no guide hand, mixed cards and time that can run out', (tester) async {
    await pumpScreen(tester, level: 3, round: GameDifficulty.gold, premium: true);
    expect(tester.widget<GestureHint>(find.byType(GestureHint)).enabled, isFalse);
    final OppositesGameState state = stateOf(tester);
    expect(state.board!.layout, PairLayout.mixed);
    expect(state.timeLimit, const Duration(seconds: 3 * 12));
    await tapCard(tester, cardsOf(state).$1);
    expect(find.byType(MemoryTimeBar), findsOneWidget);
    await tester.pump(state.timeLimit! + OppositesGameCubit.tick * 2);
    expect(stateOf(tester).phase, OppositesPhase.timeUp);
    await tester.pump(OppositesGameCubit.timeUpDuration);
    await tester.pump(const Duration(milliseconds: 500));
  });

  // HU-006 (2026-12-01): sin «todo gratis», quien ya usaba la app antes del pago
  // sigue con Premium; quien llega después, no.
  for (final (bool founder, GameDifficulty plays) in [(true, GameDifficulty.gold), (false, GameDifficulty.silver)]) {
    testWidgets('once payments exist, a ${founder ? 'founder' : 'new user'} plays ${plays.name}', (tester) async {
      final bool wasFree = AccessPolicy.everythingFree;
      AccessPolicy.everythingFree = false;
      addTearDown(() => AccessPolicy.everythingFree = wasFree);
      when(() => repository.readUserProfile())
          .thenAnswer((_) async => UserProfile(isPremium: false, isSoundEnabled: true, founder: founder));
      when(() => repository.readGameProgress(GameId.opposites))
          .thenAnswer((_) async => progressAt(5, round: GameDifficulty.gold));
      tester.view.physicalSize = portrait * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(RepositoryProvider<IPersistenceRepository>.value(
          value: repository, child: localizedApp(home: const _Launcher())));
      await tester.tap(find.text('launcher'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(stateOf(tester).gameRound, plays);
    });
  }

  testWidgets('without Premium, gold plays silver (8)', (tester) async {
    await pumpScreen(tester, level: 5, round: GameDifficulty.gold);
    expect(stateOf(tester).gameRound, GameDifficulty.silver);
  });

  testWidgets('emerald has one card without a pair, not needed to win', (tester) async {
    await pumpScreen(tester, level: 4, round: GameDifficulty.emerald, premium: true);
    final PairBoard<OppositeCard> board = stateOf(tester).board!;
    expect(board.cards.where((card) => card.unpaired), hasLength(1));
    await solve(tester);
    await tester.pump(OppositesGameCubit.lastJoinDelay);
    expect(stateOf(tester).phase, OppositesPhase.celebrating);
    await tester.pump(OppositesGameCubit.celebrationDuration);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('the screen reader names each card, and the matched ones', (tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pumpScreen(tester);
    final (String first, String partner, _) = cardsOf(stateOf(tester));
    final OppositeCard card = stateOf(tester).board!.card(first).content;
    final String name = lookupAppLocalizations(testLocale).oppositesCardName(card.name);
    expect(find.bySemanticsLabel(name), findsOneWidget);
    await tapCard(tester, first);
    await tapCard(tester, partner);
    await tester.pump(PairBoardView.joinDuration);
    expect(find.bySemanticsLabel(lookupAppLocalizations(testLocale).oppositesMatchedSemantics(name)), findsOneWidget);
    semantics.dispose();
  });

  for (final Size size in [portrait, landscape]) {
    testWidgets(
        'diamond level 8 (12 cards) fits on the compact phone, ${size.width > size.height ? 'landscape' : 'portrait'} (13.6)',
        (tester) async {
      await pumpScreen(tester, level: 8, round: GameDifficulty.diamond, size: size, premium: true);
      final PairBoard<OppositeCard> board = stateOf(tester).board!;
      expect(board.cards, hasLength(12));
      final Rect screen = Offset.zero & size;
      for (final PairCard<OppositeCard> card in board.cards) {
        final Rect rect = tester.getRect(cardFinder(card.id));
        expect(screen.contains(rect.topLeft) && screen.contains(rect.bottomRight), isTrue, reason: card.content.name);
        expect(rect.shortestSide, greaterThanOrEqualTo(64), reason: 'touch target (3.2)');
      }
    });
  }
}
