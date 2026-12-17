import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:toddler_logic/domain/entities/user_profile.dart';
import 'package:toddler_logic/domain/progress/game_progress.dart';
import 'package:toddler_logic/domain/settings/game_difficulty.dart';
import 'package:toddler_logic/domain/sound/game_sound.dart';
import 'package:toddler_logic/domain/traffic/traffic_cycle.dart';
import 'package:toddler_logic/domain/traffic/traffic_ladder.dart';
import 'package:toddler_logic/domain/traffic/traffic_street.dart';
import 'package:toddler_logic/presentation/blocs/sound/game_sound_events.dart';
import 'package:toddler_logic/presentation/blocs/traffic_game/traffic_game_cubit.dart';
import 'package:toddler_logic/presentation/blocs/traffic_game/traffic_game_state.dart';

import '../../memory_game_test_support.dart';

const Duration frame = Duration(milliseconds: 50);

/// HU-056, entrega 2: la partida del «Semáforo».
void main() {
  setUpAll(registerMemoryGameFallbacks);

  final DateTime now = DateTime(2026, 12, 17, 10);
  late MockPersistenceRepository repository;

  setUp(() {
    repository = MockPersistenceRepository();
    stubPersistenceRepository(repository);
  });

  void givenPremium() => when(() => repository.readUserProfile())
      .thenAnswer((_) async => const UserProfile(isPremium: true, isSoundEnabled: true));
  void givenProgress(GameProgress progress) =>
      when(() => repository.readGameProgress(GameId.trafficLight)).thenAnswer((_) async => progress);
  GameProgress lastSaved() =>
      verify(() => repository.saveGameProgress(GameId.trafficLight, captureAny())).captured.last as GameProgress;

  TrafficGameCubit started(FakeAsync async, {bool slow = false}) {
    final cubit = TrafficGameCubit(repository: repository, random: Random(1), now: () => now, slow: slow);
    cubit.start();
    async.flushMicrotasks();
    return cubit;
  }

  /// Avanza fotograma a fotograma hasta que [done] o un minuto.
  void driveUntil(TrafficGameCubit cubit, bool Function() done) {
    for (int i = 0; i < 1200 && !done(); i++) {
      cubit.advance(frame);
    }
  }

  /// Juega el tablero sin prisas: en verde toca cada carril.
  void playWell(TrafficGameCubit cubit) {
    for (int i = 0; i < 4000 && cubit.state.phase == TrafficPhase.playing; i++) {
      final TrafficStreet street = cubit.street!;
      for (int lane = 0; lane < street.lanes; lane++) {
        if (street.lightAt(lane) == LightPhase.green) cubit.tap(lane);
      }
      cubit.advance(frame);
    }
  }

  test('first time: the bronze tutorial, 2 cars, red first, no time, and the game counts as played', () {
    fakeAsync((async) {
      givenProgress(GameProgress.initial());
      final cubit = started(async);
      expect(cubit.state.phase, TrafficPhase.playing);
      expect(cubit.state.level, 1);
      expect(cubit.state.gameRound, GameDifficulty.bronze);
      expect(cubit.state.cars, 2);
      expect(cubit.state.queues.single, hasLength(2));
      expect(cubit.state.lights, [LightPhase.red]);
      expect(cubit.state.timeLimit, isNull);
      expect(lastSaved().lastPlayedAt, now);
      cubit.close();
    });
  });

  test('a tap in red moves nothing and blinks; in green the first car leaves and parks', () {
    fakeAsync((async) {
      givenProgress(GameProgress.initial());
      final cubit = started(async);
      expect(cubit.tap(0), TrafficTap.rush);
      expect(cubit.state.rushToken, 1);
      expect(cubit.state.rushes, 1);
      expect(cubit.state.queues.single, hasLength(2));
      driveUntil(cubit, () => cubit.state.lights.single == LightPhase.green);
      final first = cubit.state.queues.single.first;
      expect(cubit.tap(0), TrafficTap.departed);
      expect(cubit.state.departures, 1);
      expect(cubit.state.queues.single, hasLength(1));
      driveUntil(cubit, () => cubit.state.parked == 1);
      expect(cubit.state.lastParked, first);
      cubit.close();
    });
  });

  test('the third tap in the same red does not count and the light breathes (3.2)', () {
    fakeAsync((async) {
      givenProgress(GameProgress.initial());
      final cubit = started(async);
      cubit
        ..tap(0)
        ..tap(0);
      expect(cubit.tap(0), TrafficTap.ignored);
      expect(cubit.state.rushes, 2);
      expect(cubit.state.moves, 2);
      expect(cubit.state.rushToken, 2);
      expect(cubit.state.calming, [true]);
      cubit.close();
    });
  });

  test('the tutorial ends with the invitation and then level 2, without stars', () {
    fakeAsync((async) {
      givenProgress(GameProgress.initial());
      final cubit = started(async);
      playWell(cubit);
      expect(cubit.state.phase, TrafficPhase.inviting);
      async.elapse(TrafficGameCubit.invitationDuration);
      async.flushMicrotasks();
      expect(cubit.state.phase, TrafficPhase.playing);
      expect(cubit.state.level, 2);
      expect(cubit.state.cars, 3);
      cubit.close();
    });
  });

  test('without Premium, gold is played as silver (D-043)', () {
    fakeAsync((async) {
      givenProgress(progressAt(3, round: GameDifficulty.gold));
      final cubit = started(async);
      expect(cubit.state.gameRound, GameDifficulty.silver);
      expect(cubit.state.level, 2);
      expect(cubit.state.timeLimit, isNull);
      cubit.close();
    });
  });

  test('a board without rushes gives 3 stars; after a celebration, the next level', () {
    fakeAsync((async) {
      givenProgress(progressAt(3, round: GameDifficulty.bronze));
      final cubit = started(async);
      playWell(cubit);
      expect(cubit.state.phase, TrafficPhase.celebrating);
      expect(cubit.state.stars, 3);
      expect(lastSaved().position.level, 4);
      async.elapse(TrafficGameCubit.celebrationDuration);
      async.flushMicrotasks();
      expect(cubit.state.level, 4);
      cubit.close();
    });
  });

  test('from gold the clock starts with the first tap and the time can run out', () {
    fakeAsync((async) {
      givenPremium();
      givenProgress(progressAt(3, round: GameDifficulty.gold));
      final cubit = started(async);
      final Duration limit = cubit.state.timeLimit!;
      expect(limit, TrafficLadder.rounds().limitFor(GameDifficulty.gold, 3));
      cubit.advance(const Duration(milliseconds: 100));
      expect(cubit.state.timerStarted, isFalse);
      expect(cubit.state.elapsed, Duration.zero);
      cubit.tap(0);
      expect(cubit.state.timerStarted, isTrue);
      driveUntil(cubit, () => cubit.state.phase != TrafficPhase.playing);
      expect(cubit.state.phase, TrafficPhase.timeUp);
      expect(cubit.state.lossKind, TrafficLoss.fewerCars);
      expect(cubit.state.remainingFraction, 0);
      async.elapse(TrafficGameCubit.timeUpDuration);
      async.flushMicrotasks();
      expect(cubit.state.level, 2);
      cubit.close();
    });
  });

  test('a long frame counts as at most 100 ms, and nothing moves while paused', () {
    fakeAsync((async) {
      givenPremium();
      givenProgress(progressAt(3, round: GameDifficulty.gold));
      final cubit = started(async);
      cubit.tap(0);
      cubit.advance(const Duration(seconds: 30));
      expect(cubit.state.elapsed, TrafficGameCubit.longestFrame);
      expect(cubit.street!.now, TrafficGameCubit.longestFrame);
      cubit.pause();
      cubit.advance(frame);
      expect(cubit.street!.now, TrafficGameCubit.longestFrame);
      cubit.resume();
      cubit.advance(frame);
      expect(cubit.street!.now, TrafficGameCubit.longestFrame + frame);
      cubit.advance(Duration.zero);
      expect(cubit.street!.now, TrafficGameCubit.longestFrame + frame);
      cubit.close();
    });
  });

  test('with the screen reader the lights and the time last twice as long (section 6)', () {
    fakeAsync((async) {
      givenPremium();
      givenProgress(progressAt(2, round: GameDifficulty.gold));
      final cubit = started(async, slow: true);
      expect(cubit.rules.slow, isTrue);
      expect(cubit.state.timeLimit, TrafficLadder.rounds(slow: true).limitFor(GameDifficulty.gold, 2));
      cubit.close();
    });
  });

  test('two lanes from obsidian: each light and line on its own', () {
    fakeAsync((async) {
      givenPremium();
      givenProgress(progressAt(8, round: GameDifficulty.obsidian));
      final cubit = started(async);
      expect(cubit.state.lights, hasLength(2));
      expect([for (final queue in cubit.state.queues) queue.length], [3, 3]);
      playWell(cubit);
      expect(cubit.state.phase, TrafficPhase.celebrating);
      expect(cubit.state.medal, GameDifficulty.obsidian);
      cubit.close();
    });
  });

  test('taps before the board is dealt or out of play do nothing', () {
    fakeAsync((async) {
      final cubit = TrafficGameCubit(repository: repository, random: Random(1), now: () => now);
      expect(cubit.tap(0), TrafficTap.empty);
      cubit.advance(frame);
      expect(cubit.state.phase, TrafficPhase.loading);
      cubit.close();
    });
  });

  test('a failing repository still deals a board', () {
    fakeAsync((async) {
      when(() => repository.readGameProgress(GameId.trafficLight)).thenThrow(StateError('disk'));
      when(() => repository.saveGameProgress(GameId.trafficLight, any())).thenThrow(StateError('disk'));
      when(() => repository.readParentalSettings()).thenThrow(StateError('disk'));
      final cubit = TrafficGameCubit(repository: repository, random: Random(1), now: () => now);
      final List<Object> errors = [];
      cubit.stream.listen((_) {}, onError: errors.add);
      cubit.start();
      async.flushMicrotasks();
      expect(cubit.state.phase, TrafficPhase.playing);
      cubit.close();
    });
  });

  group('GameSoundEvents.traffic', () {
    const TrafficGameState playing = TrafficGameState(phase: TrafficPhase.playing, round: 1, cars: 3);

    test('leaving taps, parking rings, the last one sounds with the celebration', () {
      expect(GameSoundEvents.traffic(playing, playing.copyWith(departures: 1)), GameSound.flip);
      expect(GameSoundEvents.traffic(playing, playing.copyWith(parked: 1)), GameSound.match);
      expect(GameSoundEvents.traffic(playing.copyWith(parked: 2), playing.copyWith(parked: 3)), isNull);
      expect(GameSoundEvents.traffic(playing, playing.copyWith(phase: TrafficPhase.celebrating)), GameSound.complete);
      expect(
        GameSoundEvents.traffic(
            playing, playing.copyWith(phase: TrafficPhase.celebrating, medal: GameDifficulty.bronze)),
        GameSound.badge,
      );
      // Un toque en rojo nunca suena (HU-005).
      expect(GameSoundEvents.traffic(playing, playing.copyWith(rushes: 1, rushToken: 1)), isNull);
      expect(GameSoundEvents.traffic(playing, const TrafficGameState(phase: TrafficPhase.playing, round: 2)), isNull);
    });
  });
}
