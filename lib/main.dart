import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';

import 'data/activities/asset_activity_source.dart';
import 'data/premium/fake_premium_store.dart';
import 'data/premium/google_play_premium_store.dart';
import 'data/premium/offline_premium_store.dart';
import 'data/local/hive_persistence_config.dart';
import 'data/local/hive_persistence_repository.dart';
import 'data/platform/audioplayers_sound_effects.dart';
import 'data/platform/platform_feedback_channel.dart';
import 'domain/activities/activity.dart';
import 'domain/premium/premium_store.dart';
import 'domain/settings/access_policy.dart';
import 'domain/feedback/feedback_email.dart';
import 'domain/repositories/i_persistence_repository.dart';
import 'l10n/app_localizations.dart';
import 'presentation/blocs/app_locale/app_locale_cubit.dart';
import 'presentation/blocs/how_to_play/how_to_play_cubit.dart';
import 'presentation/blocs/play_time/play_time_cubit.dart';
import 'presentation/blocs/sound/sound_cubit.dart';
import 'presentation/blocs/premium/premium_cubit.dart';
import 'presentation/l10n/startup_locale.dart';
import 'presentation/screens/main_menu_screen.dart';
import 'presentation/theme/app_theme.dart';
import 'presentation/widgets/play_time_scope.dart';

/// Inicializa el repositorio y abre las cajas de Hive de forma asíncrona.
Future<HivePersistenceRepository> createRepository({required String hivePath}) async {
  await HivePersistenceConfig.initialize(hivePath: hivePath);
  return HivePersistenceRepository(
    levelStateBox: HivePersistenceConfig.levelStateBox,
    userProfileBox: HivePersistenceConfig.userProfileBox,
    memoryProgressBox: HivePersistenceConfig.memoryProgressBox,
    parentalSettingsBox: HivePersistenceConfig.parentalSettingsBox,
    shadowProgressBox: HivePersistenceConfig.shadowProgressBox,
    gameProgressBox: HivePersistenceConfig.gameProgressBox,
    playHistoryBox: HivePersistenceConfig.playHistoryBox,
  );
}

/// `flutter run --dart-define=PREMIUM_DEBUG=true` (HU-006 R11).
const bool _premiumDebug = bool.fromEnvironment('PREMIUM_DEBUG');

/// `--dart-define=PREMIUM_PLAY_TEST=true` (HU-006 entrega 4): la versión con
/// pago contra la tienda real de Google Play, para que un probador de licencias
/// compre sin cobro, también en un teléfono que ya era fundador.
const bool _premiumPlayTest = bool.fromEnvironment('PREMIUM_PLAY_TEST');

void main() async {
  // Asegura que los bindings de Flutter estén listos antes de inicializar Hive
  WidgetsFlutterBinding.ensureInitialized();

  // Obtiene la ruta del directorio del sistema para almacenar la base de datos local
  final directory = await getApplicationDocumentsDirectory();

  // Inicializa el repositorio local-first
  final repository = await createRepository(hivePath: directory.path);

  // Idioma: el guardado o, en el primer arranque, el del teléfono (HU-011)
  final locale = await resolveStartupLocale(
    repository: repository,
    systemLocales: WidgetsBinding.instance.platformDispatcher.locales,
  );

  // Solo en depuración y pedido a mano (HU-006 R11): la versión con pago y una
  // tienda falsa, para probar todo lo Premium sin pagar. `kDebugMode` es
  // constante: en el release esto ni se compila (test de arquitectura).
  if (kDebugMode && _premiumDebug) AccessPolicy.everythingFree = false;
  // Solo en depuración (HU-006 entrega 4): la tienda real y sin fundadores.
  if (kDebugMode && _premiumPlayTest) {
    AccessPolicy.everythingFree = false;
    AccessPolicy.foundersIgnored = true;
  }
  final IPremiumStore premiumStore = kDebugMode && _premiumDebug
      ? FakePremiumStore()
      // Google Play Billing solo existe con el pago publicado: mientras todo es
      // gratis (D-040), la app ni se conecta a la tienda, pero la Zona de
      // Padres ya muestra «Premium» a los fundadores.
      : (AccessPolicy.everythingFree ? const OfflinePremiumStore() : GooglePlayPremiumStore());

  runApp(
    ToddlerLogicApp(repository: repository, locale: locale, premiumStore: premiumStore),
  );
}

class ToddlerLogicApp extends StatefulWidget {
  final IPersistenceRepository repository;

  /// Idioma de arranque; uno de [AppLocalizations.supportedLocales]. Después se
  /// puede cambiar desde la Zona de Padres (HU-012).
  final Locale locale;

  /// Reloj del tiempo de juego diario; inyectable para tests (HU-009).
  final DateTime Function()? now;

  /// La tienda de Premium (HU-006): sin conexión mientras todo es gratis (D-040).
  /// `null` solo en tests que no tratan de Premium.
  final IPremiumStore? premiumStore;

  const ToddlerLogicApp({
    super.key,
    required this.repository,
    required this.locale,
    this.now,
    this.premiumStore,
  });

  @override
  State<ToddlerLogicApp> createState() => _ToddlerLogicAppState();
}

class _ToddlerLogicAppState extends State<ToddlerLogicApp> {
  /// La pantalla de descanso se abre desde fuera de las pantallas (HU-009).
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    final IPersistenceRepository repository = widget.repository;
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<IPersistenceRepository>.value(value: repository),
        // Correo de comentarios (HU-032): datos técnicos y app de correo.
        RepositoryProvider<IFeedbackChannel>(create: (_) => PlatformFeedbackChannel()),
        // Actividades sin pantallas (HU-047), desde los assets de la app.
        RepositoryProvider<IActivitySource>(create: (_) => AssetActivitySource()),
      ],
      child: MultiBlocProvider(
        providers: [
          // El idioma cambia en caliente desde la Zona de Padres (HU-012).
          BlocProvider<AppLocaleCubit>(
            create: (_) => AppLocaleCubit(repository: repository, initial: widget.locale),
          ),
          // Tiempo de juego diario y descanso (HU-009).
          BlocProvider<PlayTimeCubit>(
            create: (_) => PlayTimeCubit(repository: repository, now: widget.now)..start(),
          ),
          // Cómo juega: arrastrar o tocar y la mano dominante (HU-039, HU-031).
          BlocProvider<HowToPlayCubit>(create: (_) => HowToPlayCubit(repository: repository)..load()),
          // Sonidos suaves de los juegos y su interruptor (HU-005).
          BlocProvider<SoundCubit>(
            create: (_) => SoundCubit(repository: repository, effects: AudioplayersSoundEffects())..load(),
          ),
          // Premium (HU-006): lo guardado y, al arrancar, lo que diga la tienda.
          if (widget.premiumStore case final IPremiumStore store)
            BlocProvider<PremiumCubit>(
              lazy: false,
              create: (_) => PremiumCubit(repository: repository, store: store)..start(),
            ),
        ],
        child: BlocBuilder<AppLocaleCubit, Locale>(
          builder: (context, locale) => MaterialApp(
            navigatorKey: _navigatorKey,
            builder: (context, child) => PlayTimeScope(navigatorKey: _navigatorKey, child: child!),
            onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            home: const MainMenuScreen(),
          ),
        ),
      ),
    );
  }
}
