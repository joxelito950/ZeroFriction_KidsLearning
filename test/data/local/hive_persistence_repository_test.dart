import 'package:hive_ce/hive.dart';
import 'package:mocktail/mocktail.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toddler_logic/data/local/hive_persistence_repository.dart';
import 'package:toddler_logic/data/local/models/game_progress_hive_model.dart';
import 'package:toddler_logic/data/local/models/level_state_hive_model.dart';
import 'package:toddler_logic/data/local/models/memory_progress_hive_model.dart';
import 'package:toddler_logic/data/local/models/parental_settings_hive_model.dart';
import 'package:toddler_logic/data/local/models/play_day_hive_model.dart';
import 'package:toddler_logic/data/local/models/shadow_progress_hive_model.dart';
import 'package:toddler_logic/data/local/models/user_profile_hive_model.dart';
import 'package:toddler_logic/domain/entities/level_state.dart';
import 'package:toddler_logic/domain/entities/parental_settings.dart';
import 'package:toddler_logic/domain/parental/daily_play_time.dart';
import 'package:toddler_logic/domain/parental/rest_schedule.dart';
import 'package:toddler_logic/domain/settings/game_difficulty.dart';
import 'package:toddler_logic/domain/entities/user_profile.dart';
import 'package:toddler_logic/domain/settings/access_policy.dart';
import 'package:toddler_logic/domain/news/discovery.dart';

class _MockLevelStateBox extends Mock implements Box<LevelStateHiveModel> {}

class _MockUserProfileBox extends Mock implements Box<UserProfileHiveModel> {}

class _MockMemoryProgressBox extends Mock implements Box<MemoryProgressHiveModel> {}

class _FakeMemoryProgressHiveModel extends Fake implements MemoryProgressHiveModel {}

class _MockParentalSettingsBox extends Mock implements Box<ParentalSettingsHiveModel> {}

class _FakeParentalSettingsHiveModel extends Fake implements ParentalSettingsHiveModel {}

class _MockShadowProgressBox extends Mock implements Box<ShadowProgressHiveModel> {}

class _FakeShadowProgressHiveModel extends Fake implements ShadowProgressHiveModel {}

class _MockGameProgressBox extends Mock implements Box<GameProgressHiveModel> {}

class _MockPlayDayBox extends Mock implements Box<PlayDayHiveModel> {}

class _FakeLevelStateHiveModel extends Fake implements LevelStateHiveModel {}

class _FakeUserProfileHiveModel extends Fake implements UserProfileHiveModel {}

LevelStateHiveModel _levelModel(String id, {required bool completed, required int stars}) =>
    LevelStateHiveModel(levelId: id, isCompleted: completed, stars: stars);

/// Compara un modelo guardado con la entidad esperada, convirtiéndolo.
Matcher _isLevelModelOf(LevelState expected) =>
    isA<LevelStateHiveModel>().having((model) => model.toEntity(), 'toEntity()', expected);

void main() {
  // Guardar y leer sin pérdida, como en la versión con pago (HU-006): mientras
  // todo es gratis, un perfil guardado vuelve como fundador a propósito.
  late bool wasFree;
  setUpAll(() {
    wasFree = AccessPolicy.everythingFree;
    AccessPolicy.everythingFree = false;
  });
  tearDownAll(() => AccessPolicy.everythingFree = wasFree);
  setUpAll(() {
    registerFallbackValue(_FakeLevelStateHiveModel());
    registerFallbackValue(_FakeUserProfileHiveModel());
    registerFallbackValue(_FakeMemoryProgressHiveModel());
    registerFallbackValue(_FakeParentalSettingsHiveModel());
    registerFallbackValue(_FakeShadowProgressHiveModel());
  });

  group('HivePersistenceRepository', () {
    late _MockLevelStateBox levelStateBox;
    late _MockUserProfileBox userProfileBox;
    late _MockMemoryProgressBox memoryProgressBox;
    late _MockParentalSettingsBox parentalSettingsBox;
    late _MockShadowProgressBox shadowProgressBox;
    late HivePersistenceRepository repository;

    setUp(() {
      levelStateBox = _MockLevelStateBox();
      userProfileBox = _MockUserProfileBox();
      memoryProgressBox = _MockMemoryProgressBox();
      parentalSettingsBox = _MockParentalSettingsBox();
      shadowProgressBox = _MockShadowProgressBox();
      repository = HivePersistenceRepository(
        levelStateBox: levelStateBox,
        userProfileBox: userProfileBox,
        memoryProgressBox: memoryProgressBox,
        parentalSettingsBox: parentalSettingsBox,
        shadowProgressBox: shadowProgressBox,
        gameProgressBox: _MockGameProgressBox(),
        playHistoryBox: _MockPlayDayBox(),
      );
    });

    test('readAllLevelStates returns all stored levels as domain entities', () async {
      when(() => levelStateBox.values).thenReturn([
        _levelModel('level_1', completed: true, stars: 3),
        _levelModel('level_2', completed: false, stars: 0),
      ]);

      final result = await repository.readAllLevelStates();

      expect(result, [
        LevelState(levelId: 'level_1', isCompleted: true, stars: 3),
        LevelState(levelId: 'level_2', isCompleted: false, stars: 0),
      ]);
      verify(() => levelStateBox.values).called(1);
    });

    test('readLevelState returns a level state by id', () async {
      when(() => levelStateBox.get('level_1')).thenReturn(_levelModel('level_1', completed: true, stars: 2));

      final result = await repository.readLevelState('level_1');

      expect(result, LevelState(levelId: 'level_1', isCompleted: true, stars: 2));
      verify(() => levelStateBox.get('level_1')).called(1);
    });

    test('readLevelState returns null when id does not exist', () async {
      when(() => levelStateBox.get('missing_level')).thenReturn(null);

      final result = await repository.readLevelState('missing_level');

      expect(result, isNull);
      verify(() => levelStateBox.get('missing_level')).called(1);
    });

    test('saveLevelState stores the persistence model under the level id', () async {
      final level = LevelState(levelId: 'level_3', isCompleted: false, stars: 1);
      when(() => levelStateBox.put(any(), any())).thenAnswer((_) async {});

      await repository.saveLevelState(level);

      verify(() => levelStateBox.put('level_3', any(that: _isLevelModelOf(level)))).called(1);
    });

    test('saveLevelStates stores every level keyed by its id', () async {
      final levelStates = <LevelState>[
        LevelState(levelId: 'level_10', isCompleted: true, stars: 3),
        LevelState(levelId: 'level_11', isCompleted: false, stars: 1),
      ];
      when(() => levelStateBox.putAll(any())).thenAnswer((_) async {});

      await repository.saveLevelStates(levelStates);

      final saved =
          verify(() => levelStateBox.putAll(captureAny())).captured.single as Map<dynamic, LevelStateHiveModel>;
      expect(saved.keys, ['level_10', 'level_11']);
      expect(saved['level_10']!.toEntity(), levelStates[0]);
      expect(saved['level_11']!.toEntity(), levelStates[1]);
    });

    test('readUserProfile returns saved profile when it exists', () async {
      when(() => userProfileBox.get('current_user_profile'))
          .thenReturn(const UserProfileHiveModel(isPremium: true, isSoundEnabled: false));

      final result = await repository.readUserProfile();

      // Guardado antes de HU-041: había visto lo de rc.5; y antes de HU-006: fundador.
      expect(result,
          UserProfile(isPremium: true, isSoundEnabled: false, discovery: Discovery.beforeNews(), founder: true));
      verify(() => userProfileBox.get('current_user_profile')).called(1);
      verifyNever(() => userProfileBox.isNotEmpty);
    });

    test('readUserProfile returns default profile when box is empty', () async {
      when(() => userProfileBox.get('current_user_profile')).thenReturn(null);
      when(() => userProfileBox.isNotEmpty).thenReturn(false);

      final result = await repository.readUserProfile();

      expect(result, const UserProfile(isPremium: false, isSoundEnabled: true));
      verify(() => userProfileBox.get('current_user_profile')).called(1);
      verify(() => userProfileBox.isNotEmpty).called(1);
    });

    test('readUserProfile returns first value when key is missing', () async {
      when(() => userProfileBox.get('current_user_profile')).thenReturn(null);
      when(() => userProfileBox.isNotEmpty).thenReturn(true);
      when(() => userProfileBox.values)
          .thenReturn([const UserProfileHiveModel(isPremium: false, isSoundEnabled: false)]);

      final result = await repository.readUserProfile();

      expect(result,
          UserProfile(isPremium: false, isSoundEnabled: false, discovery: Discovery.beforeNews(), founder: true));
      verify(() => userProfileBox.get('current_user_profile')).called(1);
      verify(() => userProfileBox.isNotEmpty).called(1);
      verify(() => userProfileBox.values).called(1);
    });

    // HU-006 (2026-12-01): quien ya usaba la app antes del pago conserva Premium.
    test('founders: a profile saved before HU-006 is a founder; a new install and a new profile are not', () async {
      when(() => userProfileBox.get('current_user_profile'))
          .thenReturn(const UserProfileHiveModel(isPremium: false, isSoundEnabled: true));
      expect((await repository.readUserProfile())!.founder, isTrue, reason: 'saved by an earlier version');
      expect((await repository.readUserProfile())!.hasPremium, isTrue);

      when(() => userProfileBox.get('current_user_profile')).thenReturn(null);
      when(() => userProfileBox.isNotEmpty).thenReturn(false);
      expect((await repository.readUserProfile())!.founder, isFalse, reason: 'nothing saved: a new install');

      final bool wasFree = AccessPolicy.everythingFree;
      addTearDown(() => AccessPolicy.everythingFree = wasFree);
      // Mientras todo es gratis, quien guarda su perfil será fundador al llegar el pago.
      AccessPolicy.everythingFree = true;
      final UserProfileHiveModel whileFree =
          UserProfileHiveModel.fromEntity(const UserProfile(isPremium: false, isSoundEnabled: true));
      expect(whileFree.founder, isNull, reason: 'undecided while everything is free');
      expect(whileFree.toEntity().founder, isTrue);
      // Con el pago publicado, quien llega después no lo es.
      AccessPolicy.everythingFree = false;
      final UserProfileHiveModel saved =
          UserProfileHiveModel.fromEntity(const UserProfile(isPremium: false, isSoundEnabled: true));
      expect(saved.founder, isFalse, reason: 'the payments version saves it explicitly');
      expect(saved.toEntity().founder, isFalse);
      expect(UserProfileHiveModel.fromEntity(const UserProfile(isPremium: false, isSoundEnabled: true, founder: true))
          .toEntity()
          .founder, isTrue, reason: 'a founder stays a founder after saving');
    });

    // HU-006 entrega 4: la prueba real del pago lee a todos como no fundadores
    // y no decide nada al guardar.
    test('with founders ignored, a founder reads as not one and is saved undecided', () {
      final bool wasFree = AccessPolicy.everythingFree;
      addTearDown(() {
        AccessPolicy.everythingFree = wasFree;
        AccessPolicy.foundersIgnored = false;
      });
      AccessPolicy.everythingFree = false;
      AccessPolicy.foundersIgnored = true;
      expect(const UserProfileHiveModel(isPremium: false, isSoundEnabled: true, founder: true).toEntity().founder,
          isFalse);
      expect(const UserProfileHiveModel(isPremium: false, isSoundEnabled: true).toEntity().founder, isFalse);
      final UserProfileHiveModel saved =
          UserProfileHiveModel.fromEntity(const UserProfile(isPremium: true, isSoundEnabled: true));
      expect(saved.founder, isNull, reason: 'back in a normal version, still a founder');
      AccessPolicy.foundersIgnored = false;
      expect(saved.toEntity().founder, isTrue);
    });

    test('saveUserProfile stores the persistence model under the fixed key', () async {
      const userProfile = UserProfile(isPremium: true, isSoundEnabled: true);
      when(() => userProfileBox.put(any(), any())).thenAnswer((_) async {});

      await repository.saveUserProfile(userProfile);

      final saved = verify(() => userProfileBox.put('current_user_profile', captureAny())).captured.single
          as UserProfileHiveModel;
      expect(saved.toEntity(), userProfile.copyWith(discovery: Discovery.allSeen()));
    });
    test('readParentalSettings returns the defaults when nothing is stored', () async {
      when(() => parentalSettingsBox.get('current_parental_settings')).thenReturn(null);

      expect(await repository.readParentalSettings(), ParentalSettings.initial);
    });

    test('saveParentalSettings stores the persistence model under a fixed key and reads it back', () async {
      final settings = ParentalSettings(
        dailyLimitMinutes: 30,
        playTime: DailyPlayTime(day: DateTime(2026, 11, 4), played: const Duration(seconds: 754), extraMinutes: 15),
      );
      when(() => parentalSettingsBox.put(any(), any())).thenAnswer((_) async {});

      await repository.saveParentalSettings(settings);

      final saved = verify(() => parentalSettingsBox.put('current_parental_settings', captureAny())).captured.single
          as ParentalSettingsHiveModel;
      expect(saved.playedSeconds, 754);
      when(() => parentalSettingsBox.get('current_parental_settings')).thenReturn(saved);
      expect(await repository.readParentalSettings(), settings);
    });

    test('the bedtime, the naps and the 15 minutes are stored and read back (HU-038)', () async {
      final settings = ParentalSettings(
        restSchedule: RestSchedule(
            night: RestSchedule.defaultNight, naps: [RestWindow(9 * 60, 10 * 60), RestSchedule.defaultNap]),
        restAllowedUntil: DateTime(2026, 11, 20, 22, 15),
      );
      when(() => parentalSettingsBox.put(any(), any())).thenAnswer((_) async {});

      await repository.saveParentalSettings(settings);

      final saved = verify(() => parentalSettingsBox.put('current_parental_settings', captureAny())).captured.single
          as ParentalSettingsHiveModel;
      expect(saved.nightFrom, 19 * 60 + 30);
      expect(saved.naps, [540, 600, 780, 900]);
      expect(saved.toEntity(), settings);
      expect(ParentalSettingsHiveModel.fromEntity(ParentalSettings.initial).naps, isNull);
    });

    test('a damaged schedule is read as off, so the app never stays stuck on the night screen', () {
      for (final model in [
        const ParentalSettingsHiveModel(nightFrom: 1170, nightUntil: 2000),
        const ParentalSettingsHiveModel(nightFrom: 1170),
        const ParentalSettingsHiveModel(naps: [780]),
        const ParentalSettingsHiveModel(naps: [780, -1]),
        const ParentalSettingsHiveModel(nightFrom: 1200, nightUntil: 1200),
      ]) {
        expect(model.toEntity().restSchedule, RestSchedule.off);
      }
      expect(
        const ParentalSettingsHiveModel(nightFrom: 1170, nightUntil: 420).toEntity().restSchedule,
        const RestSchedule(night: RestSchedule.defaultNight),
      );
    });

    test('updateParentalSettings changes only what the update touches and saves it', () async {
      when(() => parentalSettingsBox.get('current_parental_settings'))
          .thenReturn(ParentalSettingsHiveModel.fromEntity(ParentalSettings(dailyLimitMinutes: 30)));
      when(() => parentalSettingsBox.put(any(), any())).thenAnswer((_) async {});

      final ParentalSettings next =
          await repository.updateParentalSettings((current) => current.withDifficulty(GameDifficulty.bronze));

      expect(next, ParentalSettings(dailyLimitMinutes: 30, difficulty: GameDifficulty.bronze));
      final saved = verify(() => parentalSettingsBox.put('current_parental_settings', captureAny())).captured.single
          as ParentalSettingsHiveModel;
      expect(saved.toEntity(), next);
    });

    test('updateParentalSettings starts from the defaults when nothing is stored', () async {
      when(() => parentalSettingsBox.get('current_parental_settings')).thenReturn(null);
      when(() => parentalSettingsBox.put(any(), any())).thenAnswer((_) async {});

      expect(
        await repository.updateParentalSettings((current) => current.withTimerDisabled(true)),
        ParentalSettings(timerDisabled: true),
      );
    });
  });
}
