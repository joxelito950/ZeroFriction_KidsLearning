import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:toddler_logic/domain/settings/access_policy.dart';
import 'package:toddler_logic/data/local/hive_persistence_config.dart';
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
import 'package:toddler_logic/domain/entities/user_profile.dart';
import 'package:toddler_logic/domain/news/discovery.dart';
import 'package:toddler_logic/domain/progress/game_progress.dart';

/// Ejecuta [body] en una zona aislada y devuelve los errores no capturados.
/// Un fallo de inicialización no debe dejar ninguno: ni de nuestro código ni de
/// `Hive.openBox` (hive 2.2.3 filtraba uno; `hive_ce` lo corrigió, TD-002).
Future<List<Object>> _collectUncaughtErrors(Future<void> Function() body) async {
  final uncaught = <Object>[];
  final done = Completer<void>();
  runZonedGuarded(
    () => body().whenComplete(done.complete),
    (error, _) => uncaught.add(error),
  );
  await done.future;
  await Future<void>.delayed(Duration.zero);
  return uncaught;
}

/// HivePersistenceConfig guarda estado estático, así que estos tests
/// se ejecutan en orden: primero los fallos y luego la inicialización correcta.
void main() {
  // Guardar y leer sin pérdida, como en la versión con pago (HU-006): mientras
  // todo es gratis, un perfil guardado vuelve como fundador a propósito.
  late bool wasFree;
  setUpAll(() {
    wasFree = AccessPolicy.everythingFree;
    AccessPolicy.everythingFree = false;
  });
  tearDownAll(() => AccessPolicy.everythingFree = wasFree);
  late Directory tempDir;
  late File notADirectory;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('hive_config_test_');
    notADirectory = File('${tempDir.path}${Platform.pathSeparator}not_a_dir');
    await notADirectory.writeAsString('x');
  });

  tearDownAll(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  group('HivePersistenceConfig', () {
    test('box getters throw before initialization', () {
      expect(() => HivePersistenceConfig.levelStateBox, throwsStateError);
      expect(() => HivePersistenceConfig.userProfileBox, throwsStateError);
    });

    test('a failing initialization rethrows without leaking its own unhandled error', () async {
      Object? thrown;
      final uncaught = await _collectUncaughtErrors(() async {
        try {
          await HivePersistenceConfig.initialize(hivePath: notADirectory.path);
        } catch (error) {
          thrown = error;
        }
      });

      expect(thrown, isA<FileSystemException>());
      expect(uncaught, isEmpty);
      expect(Hive.isBoxOpen(HivePersistenceConfig.levelStateBoxName), isFalse);
      expect(Hive.isBoxOpen(HivePersistenceConfig.userProfileBoxName), isFalse);
      expect(() => HivePersistenceConfig.levelStateBox, throwsStateError);
    });

    test('concurrent callers share the same failure', () async {
      final thrown = <Object>[];
      final uncaught = await _collectUncaughtErrors(() async {
        final first = HivePersistenceConfig.initialize(hivePath: notADirectory.path);
        final second = HivePersistenceConfig.initialize(hivePath: notADirectory.path);
        for (final call in [first, second]) {
          try {
            await call;
          } catch (error) {
            thrown.add(error);
          }
        }
      });

      expect(thrown, [isA<FileSystemException>(), isA<FileSystemException>()]);
      expect(thrown.first, same(thrown.last));
      expect(uncaught, isEmpty);
    });

    test('concurrent initialization opens both typed boxes once', () async {
      await Future.wait([
        HivePersistenceConfig.initialize(hivePath: tempDir.path),
        HivePersistenceConfig.initialize(hivePath: tempDir.path),
      ]);

      expect(HivePersistenceConfig.levelStateBox, isA<Box<LevelStateHiveModel>>());
      expect(HivePersistenceConfig.userProfileBox, isA<Box<UserProfileHiveModel>>());
      expect(HivePersistenceConfig.memoryProgressBox, isA<Box<MemoryProgressHiveModel>>());
      expect(Hive.isAdapterRegistered(2), isTrue);
      expect(Hive.isAdapterRegistered(0), isTrue);
      expect(Hive.isAdapterRegistered(1), isTrue);
      expect(HivePersistenceConfig.parentalSettingsBox, isA<Box<ParentalSettingsHiveModel>>());
      expect(Hive.isAdapterRegistered(3), isTrue);
      expect(HivePersistenceConfig.shadowProgressBox, isA<Box<ShadowProgressHiveModel>>());
      expect(Hive.isAdapterRegistered(4), isTrue);
      expect(HivePersistenceConfig.gameProgressBox, isA<Box<GameProgressHiveModel>>());
      expect(HivePersistenceConfig.playHistoryBox, isA<Box<PlayDayHiveModel>>());
      expect(Hive.isAdapterRegistered(5), isTrue);
    });

    test('initializing again after success is a no-op that keeps the same boxes', () async {
      final Box<LevelStateHiveModel> boxBefore = HivePersistenceConfig.levelStateBox;

      await HivePersistenceConfig.initialize(hivePath: tempDir.path);

      expect(HivePersistenceConfig.levelStateBox, same(boxBefore));
    });

    test('opened boxes persist models through the generated adapters', () async {
      final level = LevelState(levelId: 'farm_easy', isCompleted: true, stars: 3);
      final profile = const UserProfile(isPremium: true, isSoundEnabled: false)
          .copyWith(discovery: Discovery().openedGame(GameId.shadows).sawFeature(ParentsFeature.progress));

      await HivePersistenceConfig.levelStateBox
          .put(level.levelId, LevelStateHiveModel.fromEntity(level));
      await HivePersistenceConfig.userProfileBox
          .put('current_user_profile', UserProfileHiveModel.fromEntity(profile));

      expect(HivePersistenceConfig.levelStateBox.get('farm_easy')!.toEntity(), level);
      expect(
        HivePersistenceConfig.userProfileBox.get('current_user_profile')!.toEntity(),
        profile,
      );
    });
    test('parental settings survive a real write and reopen of the box, on the same local day', () async {
      final settings = ParentalSettings(
        dailyLimitMinutes: 45,
        playTime: DailyPlayTime(day: DateTime(2026, 11, 4, 23, 50), played: const Duration(minutes: 12)),
      );

      await HivePersistenceConfig.parentalSettingsBox
          .put('current_parental_settings', ParentalSettingsHiveModel.fromEntity(settings));
      await HivePersistenceConfig.parentalSettingsBox.close();
      final reopened =
          await Hive.openBox<ParentalSettingsHiveModel>(HivePersistenceConfig.parentalSettingsBoxName);

      expect(reopened.get('current_parental_settings')!.toEntity(), settings);
    });
  });
}
