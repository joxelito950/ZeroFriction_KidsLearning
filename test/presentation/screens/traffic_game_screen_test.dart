import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:toddler_logic/domain/entities/parental_settings.dart';
import 'package:toddler_logic/domain/entities/user_profile.dart';
import 'package:toddler_logic/domain/progress/game_progress.dart';
import 'package:toddler_logic/domain/repositories/i_persistence_repository.dart';
import 'package:toddler_logic/domain/settings/game_difficulty.dart';
import 'package:toddler_logic/domain/settings/how_to_play.dart';
import 'package:toddler_logic/domain/traffic/traffic_cycle.dart';
import 'package:toddler_logic/l10n/app_localizations.dart';
import 'package:toddler_logic/presentation/blocs/traffic_game/traffic_game_cubit.dart';
import 'package:toddler_logic/presentation/blocs/traffic_game/traffic_game_state.dart';
import 'package:toddler_logic/presentation/screens/traffic_game_screen.dart';
import 'package:toddler_logic/presentation/widgets/gesture_hint.dart';
import 'package:toddler_logic/presentation/widgets/memory_time_bar.dart';
import 'package:toddler_logic/presentation/widgets/traffic_light_view.dart';
import 'package:toddler_logic/presentation/widgets/traffic_street_view.dart';

import '../l10n_test_support.dart';
import '../memory_game_test_support.dart';

class _Launcher extends StatelessWidget {
  const _Launcher();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => TrafficGameScreen(random: Random(7))),
            ),
            child: const Text('launcher'),
          ),
        ),
      );
}

/// HU-056, entrega 2: la pantalla del «Semáforo».
void main() {
  setUpAll(registerMemoryGameFallbacks);

  late MockPersistenceRepository repository;

  setUp(() {
    repository = MockPersistenceRepository();
    stubPersistenceRepository(repository);
  });

  final AppLocalizations l10n = lookupAppLocalizations(testLocale);
  const Size portrait = Size(411, 914);
  const Size landscape = Size(914, 411);

  Future<void> pumpScreen(
    WidgetTester tester, {
    int level = 2,
    GameDifficulty round = GameDifficulty.bronze,
    Size size = portrait,
    Locale locale = testLocale,
    bool premium = false,
    bool leftHanded = false,
  }) async {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    when(() => repository.readGameProgress(GameId.trafficLight))
        .thenAnswer((_) async => progressAt(level, round: round));
    if (premium) {
      when(() => repository.readUserProfile())
          .thenAnswer((_) async => const UserProfile(isPremium: true, isSoundEnabled: true));
    }
    if (leftHanded) {
      when(() => repository.readParentalSettings())
          .thenAnswer((_) async => ParentalSettings(playingHand: PlayingHand.left));
    }
    await tester.pumpWidget(
      RepositoryProvider<IPersistenceRepository>.value(
        value: repository,
        child: localizedApp(locale: locale, home: const _Launcher(), repository: repository),
      ),
    );
    await tester.tap(find.text('launcher'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  TrafficGameCubit cubitOf(WidgetTester tester) =>
      tester.element(find.byType(TrafficLaneView).first).read<TrafficGameCubit>();
  TrafficGameState stateOf(WidgetTester tester) => cubitOf(tester).state;

  /// Deja pasar el tiempo, fotograma a fotograma, hasta [done].
  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    for (int i = 0; i < 600 && !done(); i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('the street, the light, the line and the header, without exceptions in both orientations',
      (tester) async {
    for (final Size size in [portrait, landscape]) {
      await pumpScreen(tester, size: size);
      expect(find.byType(TrafficLaneView), findsOneWidget);
      expect(find.byType(TrafficLightView), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('traffic-queue-0')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('traffic-game-icon')), findsOneWidget);
      expect(find.text(l10n.trafficGameTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a tap in red does not move the car; in green it crosses and parks', (tester) async {
    await pumpScreen(tester);
    expect(stateOf(tester).lights.single, LightPhase.red);
    await tester.tap(find.byKey(const ValueKey<String>('traffic-queue-0')));
    await tester.pump();
    expect(stateOf(tester).rushes, 1);
    expect(stateOf(tester).queues.single, hasLength(3));
    await pumpUntil(tester, () => stateOf(tester).lights.single == LightPhase.green);
    await tester.tap(find.byKey(const ValueKey<String>('traffic-queue-0')));
    await tester.pump();
    expect(stateOf(tester).departures, 1);
    await pumpUntil(tester, () => stateOf(tester).parked == 1);
    expect(stateOf(tester).parked, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the whole board: three cars parked and the celebration', (tester) async {
    await pumpScreen(tester, level: 3);
    await pumpUntil(tester, () {
      final TrafficGameState state = stateOf(tester);
      if (state.phase != TrafficPhase.playing) return true;
      if (state.lights.single == LightPhase.green) cubitOf(tester).tap(0);
      return false;
    });
    expect(stateOf(tester).phase, TrafficPhase.celebrating);
    expect(find.text(l10n.trafficVictoryMessage), findsOneWidget);
    await tester.pump(TrafficGameCubit.celebrationDuration);
    await tester.pump(const Duration(milliseconds: 600));
    expect(stateOf(tester).level, 4);
  });

  testWidgets('the light shows the lit lamp and, in red up to ruby, the wait ring', (tester) async {
    await pumpScreen(tester);
    expect(find.byKey(const ValueKey<String>('traffic-wait-ring')), findsOneWidget);
    final TrafficLightView light = tester.widget(find.byType(TrafficLightView));
    expect(light.light, LightPhase.red);
    await pumpUntil(tester, () => stateOf(tester).lights.single == LightPhase.green);
    expect(find.byKey(const ValueKey<String>('traffic-wait-ring')), findsNothing);
  });

  testWidgets('from gold there is a time bar; emerald has no wait ring', (tester) async {
    await pumpScreen(tester, level: 3, round: GameDifficulty.emerald, premium: true);
    expect(find.byType(MemoryTimeBar), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('traffic-wait-ring')), findsNothing);
  });

  testWidgets('two lanes from obsidian, in both orientations', (tester) async {
    for (final Size size in [portrait, landscape]) {
      await pumpScreen(tester, level: 8, round: GameDifficulty.obsidian, premium: true, size: size);
      expect(find.byType(TrafficLaneView), findsNWidgets(2));
      expect(find.byType(TrafficLightView), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  Transform laneTransform(WidgetTester tester) =>
      tester.widget(find.descendant(of: find.byType(TrafficLaneView), matching: find.byType(Transform)).first);

  testWidgets('with the left hand the lane is mirrored (3.1)', (tester) async {
    await pumpScreen(tester, leftHanded: true);
    await tester.pump();
    expect(laneTransform(tester).transform.storage[0], -1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('in Arabic, with the right hand, the lane is not mirrored (3.1)', (tester) async {
    await pumpScreen(tester, locale: const Locale('ar'));
    expect(laneTransform(tester).transform.storage[0], 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the screen reader hears the light and the first car of the line', (tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pumpScreen(tester);
    expect(find.bySemanticsLabel(l10n.trafficLightRed), findsOneWidget);
    final String first = stateOf(tester).queues.single.first.name;
    expect(find.bySemanticsLabel(l10n.trafficQueueFirst(l10n.vehiclesVehicleName(first))), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the tutorial hand waits in red and taps twice when it turns green (3.3)', (tester) async {
    await pumpScreen(tester, level: 1);
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('gesture-hint-hand')), findsOneWidget);
    // En verde toca (el círculo del toque) y después se va hasta el siguiente rojo.
    await pumpUntil(tester, () => stateOf(tester).lights.single == LightPhase.green);
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.byKey(const ValueKey<String>('gesture-hint-ripple')), findsOneWidget);
    // Un toque del niño la quita.
    await tester.tap(find.byKey(const ValueKey<String>('traffic-queue-0')));
    await tester.pump(const Duration(milliseconds: 300));
    final AnimatedOpacity faded = tester.widget(
      find.descendant(of: find.byType(GestureHint), matching: find.byType(AnimatedOpacity)).first,
    );
    expect(faded.opacity, 0);
  });

  testWidgets('every language fits', (tester) async {
    for (final Locale locale in AppLocalizations.supportedLocales) {
      await pumpScreen(tester, locale: locale);
      expect(tester.takeException(), isNull, reason: locale.languageCode);
      await tester.pumpWidget(const SizedBox());
    }
  });

  Finder passers() => find.byWidgetPredicate(
      (widget) => widget.key is ValueKey<String> && (widget.key! as ValueKey<String>).value.startsWith('traffic-passer-'));

  testWidgets('from ruby a bird or a butterfly flies by: it cannot be tapped and changes nothing (4.2)', (tester) async {
    await pumpScreen(tester, round: GameDifficulty.ruby, premium: true);
    await pumpUntil(tester, () => passers().evaluate().isNotEmpty);
    final String name = (passers().evaluate().first.widget.key! as ValueKey<String>).value;
    expect(name, anyOf('traffic-passer-bird', 'traffic-passer-butterfly'));
    final TrafficGameState before = stateOf(tester);
    await tester.tap(passers().first, warnIfMissed: false);
    await tester.pump();
    expect(stateOf(tester).moves, before.moves);
    expect(stateOf(tester).rushes, before.rushes);
    expect(tester.takeException(), isNull);
  });

  testWidgets('in emerald the ball rolls along the sidewalk, also with reduced animations', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpScreen(tester, round: GameDifficulty.emerald, premium: true, size: landscape);
    await pumpUntil(tester, () => passers().evaluate().isNotEmpty);
    expect(find.byKey(const ValueKey<String>('traffic-passer-ball')), findsOneWidget);
    expect(find.text('⚽'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('up to gold nothing but the ducks passes', (tester) async {
    await pumpScreen(tester, round: GameDifficulty.gold, premium: true);
    for (int i = 0; i < 200; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(passers(), findsNothing);
    }
  });
}
