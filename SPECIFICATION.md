# Especificación técnica · ToddlerLogic

| | |
|---|---|
| **Versión de la app** | `1.0.0-rc.5+6` (2026-11-17: ocho rondas de bronce a diamante, HU-051; medallas que se distinguen, HU-048; el niño en las celebraciones, HU-049; sombra visible al arrastrar, HU-050; Zona de Padres por filas, HU-046; historial diario, HU-034 entrega 1; traducciones revisadas v2). La `1.0.0-rc.4+5` (2026-11-12) trajo «¿Cuál es diferente?», HU-025; rondas y medallas, HU-037; sonidos, HU-005; todo gratis durante la prueba, D-040). La `1.0.0-rc.3+4` (2026-11-10) trajo Sombras sin pago y enviar comentarios. La `1.0.0-rc.2+3` fue la primera que se subió a Google Play (prueba interna, HU-014, el 2026-11-09; la `rc.1+2` no llegó a subirse). La línea base de la sección 1 es la `0.0.1-beta+1` |
| **Fecha de la línea base** | 2026-10-13 |
| **Estado** | Beta interna · solo Android · sin publicar |
| **Documentos relacionados** | [README.md](README.md) (visión de producto y alcance MVP) · [DOCUMENTATION.md](DOCUMENTATION.md) (detalle de persistencia Hive) · [BACKLOG.md](BACKLOG.md) (trabajo pendiente y refinamientos en `docs/hu/`) |

Este documento fija **cómo se construye** ToddlerLogic: arquitectura, buenas prácticas, criterios de calidad y las decisiones tomadas hasta ahora. El **qué** (visión, módulos del MVP, reglas de negocio) vive en el README. Las palabras **DEBE**, **NO DEBE** y **DEBERÍA** indican reglas obligatorias, prohibiciones y recomendaciones fuertes.

**Cómo se mantiene:** cualquier PR que cambie la arquitectura, una regla de calidad o tome una decisión de las listadas en la sección 8 DEBE actualizar este documento en el mismo PR (nueva fila en el registro de decisiones o cambio de estado de una existente).

---

## 1. Línea base 0.0.1-beta: qué hay y qué no

La versión 0.0.1-beta congela el estado tras los PRs #1–#9 más las ramas `fix/board-layout-and-tests` y esta especificación.

| Área (README) | Estado en 0.0.1-beta |
|---|---|
| Módulo 1 · Memory Game | **Implementado parcialmente.** Dos niveles con emojis: «Animales de la Granja» (4 cartas) y «Selva Sorpresa» (6 cartas). Volteo animado, emparejamiento, diálogo de victoria, guardado del nivel completado. La temática Dinosaurios Premium y su candado se descartaron: el juego de memoria es 100 % gratuito (D-028). |
| Módulo 2 · Shadow Matching | No iniciado. |
| Módulo 3 · Clasificación por tamaño | No iniciado. |
| Módulo 4 · Zona de Padres (Gatekeeper) | Solo un botón que muestra «Próximamente». |
| Premium (`is_premium`) y restauración | El campo existe en `UserProfile` y se persiste, pero la UI no lo lee. Sin Google Play Billing. |
| Ajustes (sonido, dificultad) | `isSoundEnabled` se persiste; la app no tiene audio ni pantalla de ajustes. |
| Progreso del niño | `LevelState` se guarda al ganar, pero no se muestra en ninguna pantalla. |
| UX de error amigable | Cumplido en Memory Game: sin penalizaciones ni sonidos; las cartas vuelven boca abajo tras 1,2 s. |
| Privacidad (0 permisos, sin telemetría) | Cumplido (ver 1.1). |
| Tamaño < 50 MB | Cumplido (ver 1.1). |
| Orientación | Vertical y horizontal, verificado en un moto g55 5G (Android 16). |

### 1.1 Métricas medidas en la línea base

| Métrica | Valor | Cómo se mide |
|---|---|---|
| Tests | 48 en 11 archivos, todos pasan | `flutter test` |
| Cobertura de líneas | 97,4 % (sin `*.g.dart` ni `lib/main.dart`) | sección 6.3 |
| Análisis estático | 0 incidencias | `flutter analyze` |
| APK release universal | 44,6 MB (3 ABIs; por ABI en Play será bastante menor) | `flutter build apk --release` |
| Permisos en el APK release | Ninguno visible para el usuario. Solo `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`, interno y de firma, que añade AndroidX | `aapt2 dump permissions` |
| Dependencias de red o analítica | Ninguna | `pubspec.yaml` |

---

## 2. Stack tecnológico

| Componente | Versión fijada | Rol |
|---|---|---|
| Flutter / Dart | 3.47.5 stable / 3.13.4 (restricción `sdk: '>=3.3.0 <4.0.0'`) | Framework y lenguaje |
| `bloc` / `flutter_bloc` | 9.2.1 / 9.1.1 | Gestión de estado con Cubit |
| `hive_ce` / `hive_ce_generator` | 2.22.0 / 1.12.0 (con `build_runner` 2.16.2) | Persistencia local y generación de adapters (D-014) |
| `path_provider` | 2.1.6 | Ruta del directorio de documentos de la app |
| `flutter_localizations` / `intl` | SDK / 0.20.3 | Catálogo de textos (`gen-l10n`, archivos ARB) y plurales (D-027) |
| `mocktail` | 1.0.5 | Mocks en tests |
| `flutter_lints` | 6.0.0 | Reglas de análisis estático |
| Android | `applicationId` `com.zerofriction.toddler_logic` · **minSdk 26 (Android 8.0 Oreo)** · target/compile SDK 36 · Kotlin DSL · JVM 17 | Única plataforma generada |

Las versiones exactas están en `pubspec.lock`, que se versiona (D-008).

---

## 3. Arquitectura

### 3.1 Capas y regla de dependencias

Clean Architecture en tres capas. Las dependencias **solo apuntan hacia el dominio**.

```mermaid
flowchart TB
  subgraph presentation["presentation · UI y estado"]
    screens["screens / widgets"] --> blocs["blocs (Cubits)"]
  end
  subgraph domain["domain · reglas y contratos"]
    entities["entities"]
    contracts["repositories (interfaces)"]
  end
  subgraph data["data · infraestructura"]
    local["local (Hive)"]
  end
  blocs --> contracts
  blocs --> entities
  local -- implementa --> contracts
  local --> entities
  main["main.dart · composición"] --> local
  main --> screens
```

| Capa | Puede importar | NO DEBE importar |
|---|---|---|
| `domain` | Solo Dart puro (D-012; lo comprueba `test/architecture/domain_purity_test.dart`) | `flutter`, `hive_ce` y cualquier paquete de infraestructura, `data`, `presentation` |
| `data` | `domain`, Hive, `path_provider` | `presentation`, `flutter/material` |
| `presentation` | `domain`, `flutter`, `bloc` | `data` (accede a la persistencia solo por `IPersistenceRepository`) |
| `main.dart` | Todo | Contener lógica de UI o de negocio: solo compone e inicia la app |

### 3.2 Estructura de carpetas

```
lib/
├── main.dart                          # Arranque: Hive → repositorio → idioma → ToddlerLogicApp
├── brand/                             # Rutas de las imágenes de la identidad (BrandAssets, HU-013)
├── l10n/                              # Catálogo de textos: app_<idioma>.arb (el .dart se genera; no se versiona)
├── data/local/                        # HivePersistenceConfig, HivePersistenceRepository
│   └── models/                        # Modelos de guardado Hive (+ *.g.dart generados) con fromEntity/toEntity
├── domain/
│   ├── entities/                      # LevelState, UserProfile, AppLanguage (Dart puro)
│   ├── memory/                        # Reglas del juego de memoria: escalera, estrellas, temáticas (Dart puro)
│   ├── progress/                      # StarDecay: pérdida gradual de estrellas para todos los juegos (D-031, D-037, HU-002)
│   ├── parental/                      # Control para adultos de la Zona de Padres: ParentalGate (Dart puro, HU-004) y DailyPlayTime (tiempo de juego diario, HU-009)
│   ├── settings/                      # GameDifficulty: dificultad de todos los juegos (HU-030)
│   └── repositories/                  # IPersistenceRepository
└── presentation/
    ├── blocs/<feature>/               # <feature>_cubit, _state, modelos de UI
    ├── l10n/                          # Idioma de arranque (resolveStartupLocale)
    ├── theme/                         # AppPalette (los 7 colores, D-032) y AppTheme (ColorScheme color a color) (TD-009)
    ├── screens/                       # Una pantalla por archivo
    └── widgets/                       # Widgets reutilizables de una o más pantallas
test/                                  # Refleja la estructura de lib/ (sección 6.1)
tool/                                  # Scripts de desarrollo (coverage_check.dart)
```

Cada módulo nuevo (Shadow Matching, Clasificación, Zona de Padres) DEBE seguir la misma forma: `presentation/blocs/<modulo>/`, `presentation/screens/<modulo>_screen.dart` y, si necesita reglas propias, entidades e interfaces en `domain`. La Zona de Padres es un contexto independiente: los juegos NO DEBEN conocer las restricciones parentales; la capa de UI decide el acceso (README, «Segregación de Dominios»).

### 3.3 Arranque y composición

1. `WidgetsFlutterBinding.ensureInitialized()`.
2. `getApplicationDocumentsDirectory()` da la ruta de Hive.
3. `HivePersistenceConfig.initialize()` registra los adapters y abre las cajas. Es idempotente y segura ante llamadas concurrentes (detalle en DOCUMENTATION.md).
4. Se crea `HivePersistenceRepository` y se inyecta con `RepositoryProvider<IPersistenceRepository>` en la raíz de `ToddlerLogicApp`.
5. Cada pantalla crea su Cubit con `BlocProvider` leyendo el repositorio del contexto. Los Cubits de toda la app se crean en la raíz: `AppLocaleCubit` (idioma, HU-012) y `PlayTimeCubit` (tiempo de juego diario, HU-009).
6. `PlayTimeScope` va en `MaterialApp.builder`, por encima del navegador: avisa a `PlayTimeCubit` de si la app está en primer plano y, con el límite alcanzado, abre la pantalla de descanso con la `navigatorKey` de la app (HU-009).

### 3.4 Persistencia

| Caja Hive | Modelo de guardado → entidad | Clave | typeId |
|---|---|---|---|
| `level_states` | `LevelStateHiveModel` → `LevelState` | `levelId` | 0 |
| `user_profile` | `UserProfileHiveModel` → `UserProfile` | `current_user_profile` | 1 |
| `memory_progress` | `MemoryProgressHiveModel` → progreso con rondas | `current_memory_progress` | 2 |
| `parental_settings` | `ParentalSettingsHiveModel` → `ParentalSettings` | `current_parental_settings` | 3 |
| `shadow_progress` | `ShadowProgressHiveModel` → progreso con rondas | `current_shadow_progress` | 4 |
| `game_progress` | `GameProgressHiveModel` → progreso con rondas (juegos que nacen con las rondas) | nombre del juego (`oddOneOut`) | 5 |
| `play_history` | `PlayDayHiveModel` → `PlayDay` (HU-034) | fecha `aaaa-mm-dd` | 6 |

- Las cajas guardan **modelos de guardado** (`data/local/models/`), nunca entidades de dominio. El repositorio convierte con `fromEntity`/`toEntity`; las reglas de negocio (por ejemplo, estrellas entre 0 y 3) las valida la entidad al convertir.
- `test/data/local/hive_v2_compatibility_test.dart` y los fixtures de `test/fixtures/hive_v2/` garantizan que el formato en disco no cambia. Si cambia, el test falla.

- Campos de `UserProfileHiveModel`: 0 `isPremium`, 1 `isSoundEnabled`, 2 `languageCode` (opcional, HU-011; los perfiles anteriores lo leen como `null`), 3 `gameOpens` (`Map<String, int>`, veces abierto cada juego por el nombre de su `GameId`, hasta 3) y 4 `seenFeatures` (`List<String>`, filas de la Zona de Padres vistas), ambos de HU-041: en un perfil anterior son `null` y se leen como «visto lo de `1.0.0-rc.5`» (`Discovery.beforeNews`); un perfil nuevo se guarda con todo visto. 5 `highestSeenDate` (`DateTime`, HU-042): la fecha más alta que ha visto la app, para que cambiar la fecha del teléfono no abra ediciones especiales (D-043); en un perfil anterior es `null`. 6 `activityHiddenOn` (`DateTime`, HU-047 P13): el día en que se ocultó la tarjeta «Idea para hoy»; vuelve al día siguiente. El próximo índice libre es 7.
- Campos de `MemoryProgressHiveModel` (HU-001): 0 `currentLevel`, 1 `hasBadge`, 2 `bestStarsByLevel` (nivel → estrellas), 3 `achievedAtByLevel` (nivel → fecha), 4 `lastPlayedAt`. **Desde HU-037 (rondas):** 5 `round` (nombre de la ronda), 6 `medals` (rondas con medalla), 7 `bestStarsByRoundLevel` y 8 `achievedAtByRoundLevel` (clave `ronda × 10 + nivel`), 9 `tutorialFalls`. **Desde HU-034:** 10 `stuckLevel` y 11 `stuckFalls` (nivel donde el niño se atasca y veces que ha vuelto a bajar de él; sin ellos, «sin atascar»). Con el progreso con rondas, 0 es el nivel dentro de la ronda, 1 dice si hay alguna medalla y 2 y 3 ya no se escriben (índices reservados). Sin el campo 5, lo guardado es de antes de las rondas y se migra a Normal al leerlo (`test/fixtures/progress_rc3/`). El próximo índice libre es 12.
- Campos de `ShadowProgressHiveModel` (HU-007, mismo formato que la memoria): 0 `currentLevel`, 1 `hasMedal`, 2 `bestStarsByLevel`, 3 `achievedAtByLevel`, 4 `lastPlayedAt` y, desde HU-037, los mismos 5 a 11 que la memoria. El próximo índice libre es 12. El récord por nivel (`LevelRecord`) y la pérdida de logros (`StarDecay.settle`) son comunes a los dos juegos.
- Campos de `GameProgressHiveModel` (HU-037, HU-025): 0 `round`, 1 `level`, 2 `medals`, 3 `bestStarsByRoundLevel`, 4 `achievedAtByRoundLevel`, 5 `lastPlayedAt`, 6 `tutorialFalls` y, desde HU-034, 7 `stuckLevel` y 8 `stuckFalls`. El próximo índice libre es 9.
- Campos de `PlayDayHiveModel` (HU-034 R3): 0 `day` (medianoche local), 1 `secondsByGame` (nombre de `GameId` → segundos; un juego desconocido se ignora al leer), 2 `outsideSeconds` (menú y pantallas comunes). Solo se guardan hoy y los 5 días anteriores: lo más antiguo se borra al leer. El próximo índice libre es 3.
- Campos de `ParentalSettingsHiveModel` (HU-009): 0 `dailyLimitMinutes` (`null` es «sin límite»), 1 `playDay` (medianoche local del último día jugado), 2 `playedSeconds`, 3 `extraMinutes` (los «15 minutos más» de ese día). Desde HU-030: 4 `difficulty` (nombre de `GameDifficulty`; `null` es Normal) y 5 `timerDisabled`. Desde HU-016: 6 `keepStars` y 7 `starDecayResumedAt` (cuándo se volvió a activar la pérdida). Desde HU-038: 8 `nightFrom` y 9 `nightUntil` (la hora de dormir, en minutos desde la medianoche; `null` sin ella), 10 `naps` (`List<int>`: desde y hasta de cada siesta, seguidos; `null` sin siestas) y 11 `restAllowedUntil` (fin de los «15 minutos más» dados en un descanso). Un horario dañado o que no cumple las reglas se lee como apagado. Desde HU-039 y HU-031: 12 `moveMode` (nombre de `MoveMode`; `null` es «Ambas») y 13 `playingHand` (nombre de `PlayingHand`; `null` es la derecha). El próximo índice libre es 14. Los cambios se guardan con `updateParentalSettings`, que lee y escribe sin `await` en medio para que el tiempo de hoy (HU-009) y los ajustes de los juegos no se pisen.
- Los `typeId` y los índices `@HiveField` **NO DEBEN reutilizarse ni cambiar de significado**, porque romperían los datos ya guardados en los dispositivos. Un campo eliminado deja su índice reservado. El próximo `typeId` libre es **7** (el 4 es el progreso de Sombras, el 5 el progreso común de los juegos nuevos, HU-025, y el 6 el historial de juego, HU-034). Los juegos nuevos no necesitan typeId propio: usan la caja `game_progress` con su clave. `LevelState` (typeId 0) dejará de usarse cuando el juego pase a `MemoryProgress` (HU-001, entrega 3); su typeId queda reservado.
- Identificadores de nivel en uso: `farm_easy`, `wild_medium`. Un `levelId` ya publicado NO DEBE renombrarse.

### 3.5 Estado (Cubit)

- Un Cubit por pantalla o feature; recibe sus dependencias por constructor y como interfaces.
- El estado es inmutable: campos `final`, `copyWith`, igualdad por valor. Una lista ya emitida NO DEBE mutarse (crea una copia antes de modificarla).
- Toda operación asíncrona que vuelva a emitir DEBE comprobar `isClosed` después de cada `await`.
- Los errores de infraestructura se reportan con `addError` (llegan a `onError` / `BlocObserver`) y **nunca interrumpen la experiencia del niño** (D-010).

---

## 4. Buenas prácticas

### 4.1 Código

- Las reglas de `flutter_lints` aplican; `flutter analyze` DEBE terminar con 0 incidencias.
- Nombres de código en inglés; comentarios y documentación en español (convención actual del repo).
- **Ningún texto visible se escribe en el código:** todos salen del catálogo (`AppLocalizations.of(context)`), incluidas las etiquetas de accesibilidad. Un texto nuevo se añade primero a `lib/l10n/app_en.arb` con su `@descripción` para los traductores, y después a los otros 8 idiomas. Lo comprueban `test/architecture/no_hardcoded_texts_test.dart` y `test/l10n/arb_parity_test.dart` (D-027).
- **RTL (árabe):** se usan APIs direccionales (`EdgeInsetsDirectional`, `AlignmentDirectional`, `PositionedDirectional`, `TextAlign.start`/`end`); nunca `left`/`right` para elementos con sentido de lectura. Los iconos con dirección se invierten en RTL (D-027).
- Widgets y Cubits con una sola responsabilidad. Una pantalla que pase de unas 250 líneas DEBERÍA dividirse en widgets privados o en `widgets/`.
- Los widgets que los tests buscan llevan `ValueKey` estables (por ejemplo `memory-card-$index`). Cambiar una key implica actualizar los tests en el mismo PR.
- Los archivos se guardan en UTF-8 **sin BOM**.

### 4.2 Experiencia infantil (requisitos de UI)

- Sin penalizaciones, contadores negativos ni sonidos estridentes ante un error; la corrección es suave y animada.
- Ningún tablero de juego DEBE requerir scroll ni recortar elementos, en vertical u horizontal, en pantallas desde 914 × 411 dp (D-011, D-013).
- Las zonas táctiles DEBERÍAN ser grandes: las cartas actuales ocupan toda su celda de la cuadrícula.
- Los elementos interactivos llevan `Semantics` con una etiqueta en español (ver `MemoryCardWidget`).
- **Colores:** la app usa **solo** los 7 colores de la paleta ([docs/brand/PALETA.md](docs/brand/PALETA.md), D-032) y sus transparencias. NO DEBEN usarse `Colors.*` de Material (salvo `Colors.transparent`), literales `Color(0x…)` fuera de `AppPalette` ni `ColorScheme.fromSeed`. El texto solo va en las combinaciones de la paleta que cumplen 4,5:1; coral y ámbar son decorativos; el azul petróleo se reserva para lo que se toca. Lo comprueba `test/architecture/palette_test.dart` (TD-009). Un color nuevo exige cambiar PALETA.md con su propia decisión.
- **Texto ampliado del sistema (TD-007):** las pantallas de adultos DEBEN funcionar hasta la escala 2,0 (el máximo de Android), desplazándose si hace falta, sin ocultar nunca la respuesta del desafío ni el teclado. El juego limita su texto a 1,3 (`MemoryGameScreen.maxTextScale`) y los símbolos de las cartas no siguen la escala. Lo comprueban los tests de diseño a 1,0 y 2,0.
- Las acciones de adulto (compras, ajustes, enlaces externos, peticiones de permiso) DEBEN quedar tras el control para adultos (D-029, desde HU-004).
- Toda pantalla de adultos DEBE envolverse en `AdultSessionGuard`: vuelve al menú tras 1 minuto sin toques, en segundo plano o con la pantalla apagada (HU-004 R7).
- Dentro de un juego NO DEBE haber botones que saquen al niño de él: las transiciones tras ganar o perder son automáticas (D-022, desde HU-001).
- Toda pantalla DEBE proteger el «atrás» del sistema pidiendo repetir el gesto, con un aviso pequeño y sin botones (D-025, desde HU-001).
- El tiempo, si existe, se muestra sin números, sin rojo y sin sonidos (D-021).
- **Tiempo de juego diario (HU-009):** toda pantalla de juego DEBE avisar a `PlayTimeCubit.setBoardInProgress` de si hay un tablero empezado (o su celebración), para que el límite diario no lo corte a medias; un tablero recién repartido no cuenta. El Cubit del juego no sabe nada del límite: lo avisa su pantalla. Toda pantalla de adultos, al envolverse en `AdultSessionGuard`, detiene el contador.
- **Tutorial visual (HU-022):** todo juego DEBE enseñar su gesto con `GestureHint` (una mano sin texto ni sonido que aparece si el niño no toca nada en 4 s y se va al primer toque), sin cambiar el juego ni arrancar su tiempo.

### 4.3 Privacidad y seguridad

- NO DEBEN añadirse dependencias de analítica, publicidad, crash reporting remoto ni acceso a red sin una decisión explícita registrada en la sección 8.
- Todo permiso nuevo en el APK release DEBE justificarse en la sección 8. Excepción prevista: `com.android.vending.BILLING` cuando se integre Google Play Billing (D-017).
- No se guardan datos personales del niño: solo progreso de niveles y preferencias.

### 4.4 Dependencias

- Cada dependencia nueva DEBE justificarse en el PR (qué resuelve, si se mantiene activamente y cuánto aumenta el tamaño del APK).
- Se prefiere el SDK de Flutter y Dart a un paquete externo, y los emojis o assets vectoriales a imágenes rasterizadas.

---

## 5. Flujo de trabajo

- **Ramas:** `main` contiene solo versiones publicables; `develop` es la rama de integración. El trabajo se hace en `feature/*`, `fix/*` o `docs/*` creadas desde `develop`, y se integra por PR hacia `develop`. Las versiones pasan de `develop` a `main` por PR.
- **Commits:** prefijos de Conventional Commits (`feat:`, `fix:`, `docs:`, `test:`, `refactor:`, `chore:`).
- **Versionado:** SemVer con sufijo de pre-release en `pubspec.yaml` (`MAJOR.MINOR.PATCH-rc.N+BUILD` para la prueba cerrada y `MAJOR.MINOR.PATCH+BUILD` en producción, HU-014 R1). El número `+BUILD` es el `versionCode` de Android y DEBE subir en cada build que se distribuya. En cada release se actualiza también `AppRelease.builtOn` (`lib/domain/settings/app_release.dart`): las ediciones especiales solo se abren hasta 13 meses después (D-043).
- **Corrección de fallos:** primero un test que reproduzca el fallo y falle; después la corrección.
- **Checklist de calidad.** El CI (`.github/workflows/ci.yml`, D-016) la ejecuta en cada PR hacia `develop` o `main` y en cada push a esas ramas; el check se llama `CI / quality`. Conviene ejecutarla también en local antes de abrir el PR:

```powershell
flutter pub get
dart run build_runner build
flutter analyze                          # 0 incidencias
flutter test --coverage                  # todos pasan
dart run tool/coverage_check.dart        # umbrales de la sección 6.3
flutter build appbundle --release        # el AAB de release compila (HU-014)
dart run tool/check_release_permissions.dart   # sin permisos (HU-014 R3)
```

Antes de **subir** un AAB a Google Play: `dart run tool/check_upload_signature.dart` (HU-014 R2) y el resto de pasos de [docs/store/README.md](docs/store/README.md).

Un cambio de UI DEBERÍA probarse además en un dispositivo real o en un emulador, en las dos orientaciones.

**Prueba rápida en los emuladores (decidido el 2026-11-20, TD-015).** Cada desarrollo termina con una prueba de funcionamiento en los dos extremos que soporta la app, antes de abrir el PR:

```powershell
powershell -File tool/smoke.ps1      # LowEnd_API26 (Android 8.0) y Medium_Phone_API_37.0
```

| Emulador | Para qué |
|---|---|
| `LowEnd_API26` | La versión más antigua que se soporta (Android 8.0, API 26, D-026), con 2 núcleos, 2 GB, 720 × 1280 y GPU por software: también sirve para medir TD-013 |
| `Medium_Phone_API_37.0` | La versión más reciente de Android |

La prueba (`integration_test/smoke_test.dart`) arranca la app real, entra y sale de los cuatro juegos y abre el desafío de la Zona de Padres. Un cambio en un juego DEBERÍA añadir allí su comprobación más básica.

---

## 6. Testing y cobertura

### 6.1 Tipos de test y ubicación

| Tipo | Qué cubre | Herramientas | Ejemplo |
|---|---|---|---|
| Unitario | Entidades, modelos, Cubits | `flutter_test`, `mocktail` | `memory_game_cubit_test.dart` |
| Widget | Pantallas y widgets, navegación, diálogos | `testWidgets`, `MockPersistenceRepository` | `memory_game_screen_test.dart` |
| Integración local | Hive real en un directorio temporal | `dart:io`, Hive | `hive_persistence_config_test.dart` |
| Layout | Sin overflow ni recortes en tamaños de teléfono, en ambas orientaciones y en los 9 idiomas (incluido árabe en RTL) | `tester.view.physicalSize`, `FakeViewPadding`, `lookupAppLocalizations` | `responsive_layout_test.dart` |

- `test/` refleja la estructura de `lib/` (`lib/x/y.dart` se prueba en `test/x/y_test.dart`).
- Los mocks y stubs compartidos viven en `test/presentation/memory_game_test_support.dart`.
- Cada pantalla de juego nueva DEBE tener tests de layout en vertical y horizontal con al menos los dos tamaños de referencia (1129 × 508 dp y 914 × 411 dp), en **todos los idiomas** del catálogo.
- Los tests que buscan textos fijan el idioma explícitamente (`test/presentation/l10n_test_support.dart`, español por defecto).

### 6.2 Qué se espera probar

- Cada regla de negocio del Cubit: caminos de éxito, error y casos límite (índices fuera de rango, toques durante el procesamiento).
- `copyWith`, igualdad y validaciones de cada entidad o modelo.
- Los fallos de persistencia: la UI sigue funcionando y el error se reporta.

### 6.3 Cobertura mínima exigida

| Regla | Umbral |
|---|---|
| Cobertura total de líneas | **≥ 90 %** |
| Cobertura por archivo | **≥ 80 %** |
| Archivos nuevos o modificados en un PR | DEBERÍAN alcanzar ≥ 90 % |
| Excluidos del cálculo | Código generado (`*.g.dart` y `lib/l10n/app_localizations*.dart`) y `lib/main.dart` (arranque dependiente de la plataforma; se verifica al ejecutar la app) |

El script `tool/coverage_check.dart` aplica estos umbrales sobre `coverage/lcov.info` y termina con código de salida 1 si no se cumplen. La medida es de **líneas**: subir un umbral exige actualizar el script y esta tabla en el mismo PR.

---

## 7. Configuración del entorno de desarrollo

Verificado en Windows 11 con Flutter 3.47.5 en el PATH, Android Studio, el Android SDK 36 con cmdline-tools y licencias aceptadas, y VS Code con las extensiones Dart y Flutter. Pasos de instalación en el README. Particularidades conocidas:

- El emulador `Medium_Phone_API_37.0` puede mostrar la app en negro tras arrancar desde un snapshot con el sistema sobrecargado. Solución: arranque en frío (`-no-snapshot-load` o *Cold Boot Now* en Android Studio).
- **Firma de release (D-019, TD-003):** `android/app/build.gradle.kts` lee `android/key.properties` (ignorado por git) con `storeFile`, `storePassword`, `keyAlias` y `keyPassword`. El keystore vive fuera del repositorio (`%USERPROFILE%\.android\keys\`). Sin ese archivo, el *release* se firma con debug y Gradle lo avisa (solo visible con `flutter build -v`). Guía para generar la clave y comprobar la firma en `docs/td/TD-003-firma-release.md`.
- En PowerShell 5.1, `Set-Content -Encoding utf8` añade BOM y `Get-Content -Raw` corrompe las tildes. Edita los archivos con el IDE o con herramientas que respeten UTF-8.

---

## 8. Registro de decisiones

| ID | Decisión | Motivo | Estado |
|---|---|---|---|
| D-001 | Flutter, con Android como primera plataforma | Un solo código base, rendimiento nativo; iOS se podrá añadir más adelante | Vigente |
| D-002 | Cubit (`flutter_bloc`) para el estado | Flujo unidireccional y fácil de testear, sin la ceremonia de los eventos de Bloc | Vigente |
| D-003 | Persistencia local con Hive; sin backend | Local-first, funciona sin conexión, coste de infraestructura cero | Vigente |
| D-004 | Emojis como contenido de las cartas | Cero assets: menor tamaño y sin licencias de imágenes | Vigente (revisable para temáticas premium) |
| D-005 | Material 3 con color semilla pastel `#98FFD9` | Estética calmada y coherente para niños | **Sustituida por D-032** (2026-10-27): el tema deja de generarse desde una semilla |
| D-006 | `applicationId` `com.zerofriction.toddler_logic` | Es permanente una vez publicada la app en Google Play | Vigente · **no cambiar tras publicar** |
| D-007 | `flutter_lints` 6 como base de análisis | Estándar recomendado para apps Flutter | Vigente |
| D-008 | Se versiona `pubspec.lock`; no se versionan `*.g.dart` | Compilaciones reproducibles; el código generado se regenera con `build_runner` | Vigente |
| D-009 | Siempre 3 estrellas al completar un nivel | A los 3 años se celebra el logro, no la eficiencia | **Sustituida por D-030** (estrellas según los movimientos) |
| D-010 | Los errores de persistencia se reportan con `addError` y no se muestran al niño | La victoria nunca debe interrumpirse por un fallo técnico | Vigente |
| D-011 | El tablero elige el número de columnas que da las cartas más grandes, solo con filas completas | Evita tableros 3+1 y cartas recortadas en cualquier orientación | Vigente · con HU-001 debe admitir hasta 16 cartas |
| D-012 | El dominio es Dart puro; la persistencia usa modelos de guardado propios en `data/local/models/` con los mismos typeIds e índices de campo | Cumple la arquitectura del README y desacopla el formato en disco de las reglas de negocio | Vigente desde TD-004 (antes: deuda aceptada) |
| D-013 | Se soportan vertical y horizontal | Los niños giran el teléfono; bloquear la orientación es peor experiencia | Vigente |
| D-014 | Persistencia con `hive_ce` (continuación mantenida de Hive v2), conservando `@HiveType`/`@HiveField` y los typeIds | Hive 2.2.3 no se publica desde 2022 y su generador fijaba `analyzer` 6.4.1; `hive_ce` usa `analyzer` 14, corrige la fuga de errores de `openBox` y lee los datos de Hive 2.2.3 (test con fixtures en `test/fixtures/hive_v2/`) | Vigente desde TD-002. El estilo `@GenerateAdapters` de `hive_ce` se evaluará con TD-004 |
| D-015 | Interfaz solo en español, con los textos en el código | Mercado inicial hispanohablante | **Sustituida por D-027** (HU-011) |
| D-016 | La checklist de calidad de la sección 5 se ejecuta en GitHub Actions (`CI / quality`) con la misma versión de Flutter que en local; GitHub bloquea la fusión si falla | Las reglas de calidad no dependen de la disciplina manual (TD-001) | Vigente desde TD-001 · el bloqueo de fusión requiere activar la protección de ramas en GitHub |
| D-017 | La monetización usará Google Play Billing (pago único) | Lo exige Google Play para contenido digital; añadirá el permiso `BILLING` | Planificada |
| D-018 | Cobertura mínima de líneas: 90 % total y 80 % por archivo (sección 6.3) | Equilibra seguridad y velocidad; la línea base está en 97,4 % | Vigente |
| D-019 | El *release* se firma con la clave de subida del dueño, leída de `android/key.properties` (fuera de git). Sin ese archivo, firma con debug y avisa | Google Play rechaza lo firmado con debug; el CI y otros equipos no tienen la clave (TD-003) | Vigente · cerrada con TD-003 (2026-10-29) |
| D-020 | El juego de memoria es un único modo progresivo: escalera 2×2 → 2×3 → 2×4 → 3×4 → 4×4 y límites sin tiempo → 90 → 60 → 45 → 30 s. Al perder se baja un nivel conservando el límite. Insignia dorada al superar el 4×4; después se vuelve al 2×2 sin tiempo | Progreso adaptado al ritmo del niño, con un reto final alcanzable (análisis de viabilidad en HU-001) | Aprobada · se implementa en HU-001 |
| D-021 | El tiempo se muestra como una barra que se vacía: sin números, sin rojo, sin sonidos. Perder se comunica como ayuda («Probemos con menos cartas») | Introduce un cronómetro sin contradecir «sin mecánicas frenéticas ni penalizaciones» del README | Aprobada · se implementa en HU-001 |
| D-022 | Dentro de un juego no hay botones que saquen al niño: tras ganar o perder, la app avanza sola con una transición suave. Se sale con «atrás» del sistema, protegido por D-025 | Los niños tocan botones sin intención, salen del juego y necesitan a un adulto para volver | Aprobada · aplica a todos los juegos desde HU-001 |
| D-023 | Cada juego superado por completo se muestra en dorado en el menú, de forma permanente | Recompensa visible y extensible a los juegos futuros | Ajustada por D-030: el dorado es **progresivo** según las estrellas (HU-002); la insignia de superar el juego se muestra como medalla (HU-001) |
| D-024 | El contenido de cada tablero es una temática elegida al azar, con emojis de la versión **Emoji 5.0 o anterior** | Variedad sin assets; con `minSdk` 26 (D-026), Emoji 5.0 es lo máximo que se ve en todos los dispositivos | Aprobada · se implementa en HU-001 |
| D-025 | **Salida protegida:** todo «atrás» del sistema pide repetir el gesto en 2 s, con un aviso pequeño sin botones ni pantalla completa. La única salida directa es el botón «Salir» del menú. Los gestos de inicio y recientes no se pueden interceptar (limitación de Android) | Evita salidas accidentales sin añadir botones que el niño pueda tocar | Aprobada · aplica a toda la app desde HU-001 |
| D-026 | Versión mínima de Android: **8.0 Oreo (API 26)**, fijada explícitamente en `android/app/build.gradle.kts` y no heredada de Flutter | Garantiza Emoji 5.0 (incluye 🦕 🦖 para la temática Dinosaurios) y mantiene la compatibilidad con dispositivos antiguos. Todo emoji de la app, incluida la UI fuera de los juegos, DEBE ser de Emoji 5.0 o anterior | Vigente desde 2026-10-18 · La mascota 🧸 (Emoji 11.0) y los iconos de los juegos se retiraron en TD-006; la identidad visual se define en HU-013 |
| D-027 | **Multiidioma:** 9 idiomas (inglés de EE. UU. por defecto y plantilla, español neutro, portugués de Brasil, alemán, japonés, francés, italiano, coreano y árabe RTL) desde un catálogo ARB con `gen-l10n`. El idioma se toma del teléfono en el primer arranque y se guarda en `UserProfile.languageCode`; después manda el guardado. La marca «ToddlerLogic» no se traduce | Llegar a varios mercados sin textos en el código; el idioma del niño no cambia por sorpresa | Vigente desde HU-011. Traducciones en borrador hasta su revisión externa (`docs/i18n/REVISION.md`); cambiarlo será una opción de la Zona de Padres (HU-012) |
| D-028 | **Modelo de acceso por juego:** el juego de memoria es **100 % gratuito**, sin candados ni contenido Premium, y sirve de muestra completa del contenido y la funcionalidad de la app. Los juegos siguientes combinan niveles gratis y niveles Premium, o son 100 % Premium; el modelo de cada uno se decide al refinarlo. **Precisado el 2026-11-10 (HU-037 P6):** Sombras, 80 % o más gratis; el tercer juego, alrededor del 50 %; los demás, 100 % Premium con ediciones especiales gratis por un tiempo (HU-042). «Jugar sin tiempo» es Premium en todos. **Sin cortes (2026-11-11):** lo Premium empieza siempre al final de una ronda (una ronda entera, como Imposible en «¿Cuál es diferente?») o como niveles extra al final de cada ronda (el nivel 8 de Sombras), nunca a mitad de una ronda; sin Premium, la última ronda gratis se repite como tras el oro | Las familias prueban todo lo que ofrece la app antes de pagar (freemium ético del README) | Vigente desde 2026-10-20. Descarta HU-002 y HU-003 |
| D-029 | **Control para adultos (parental gate):** se entra con doble toque (aviso pequeño, 2 s, como D-025) y se supera una multiplicación escrita en palabras (factores del 3 al 9) respondida con un teclado numérico propio con las cifras en orden aleatorio. Al fallar: mensaje con los intentos que quedan, «Reintentar», «X» y «Volver al menú», y vuelta automática al menú a los 5 s, sin esperas ni bloqueos. Mínima exposición: se cierra al salir, al apagar la pantalla, en segundo plano o tras 1 minuto sin acciones. Toda compra, enlace externo o petición de permiso pasa por este control | Imposible de superar por azar para un niño de 3 años y válido para Apple (ejemplo de tarea matemática) | Vigente desde HU-004 (2026-10-26) |
| D-030 | **Estrellas y dorado:** cada nivel da 3★ si se gana en como mucho mínimo + número de nivel movimientos, 2★ hasta el doble del mínimo, 1★ hasta el triple, y ninguna por encima. Cada nivel guarda su mejor resultado. El icono del juego se vuelve dorado en proporción a las estrellas (mejor de cada nivel ÷ niveles × 3); 100 % = 3★ en todos los niveles. La celebración es igual de alegre con cualquier número de estrellas. La insignia por superar el último nivel es un logro aparte | Progreso visible y exigente pero alcanzable (simulación en HU-002) | Aprobada · estrellas en HU-001, icono dorado en HU-002. Sustituye a D-009 y ajusta D-023 |
| D-031 | **Los logros se mantienen con la práctica:** tras 7 días sin jugar a un juego, sus estrellas se van perdiendo una a una cada 3 días, empezando por la más antigua, hasta quedar sin dorado. Se recuperan volviendo a ganar los niveles. La insignia no se pierde. Sin mensajes negativos | Control de progreso y refuerzo de las habilidades (decisión del product owner) | Aprobada · se implementa en HU-002. Riesgo aceptado: va contra la idea de «sin penalizaciones» y se parece a las «rachas» que el borrador del código infantil del ICO desaconsejaba. Los padres podrán desactivarla (HU-016) |
| D-032 | **Paleta de colores cerrada:** teal profundo `#00454D` (marca, texto, símbolos), crema cálido `#FFF2E2` (fondo), coral suave `#D9735F` y ámbar `#ECA463` (acentos decorativos), dorado `#A86B12` (progreso de juego), azul petróleo `#176B78` (acción principal, acento frío) y blanco `#FFFFFF` (texto sobre acción, superficies). Solo se permiten sus transparencias; ningún desarrollador ni historia DEBE añadir otro color sin cambiar la paleta con una decisión nueva. Detalle, contrastes y reglas de uso en [docs/brand/PALETA.md](docs/brand/PALETA.md) **Ampliada el 2026-11-11 (HU-037 P17):** bronce `#B0603C` y plata `#748A8E`, solo para las medallas y el color de las rondas Fácil y Normal; tonos cercanos a los de la paleta, como pidió el dueño. | Identidad reconocible y coherente («base cálida + acción fría»: el botón destaca sin romperla) y contraste accesible verificado | Aprobada el 2026-10-27 (dueño del producto) · sustituye a D-005 · se aplica en TD-009 y en la identidad de HU-013 |
| D-033 | **Sin copia de seguridad automática:** el manifiesto declara `allowBackup="false"` y unas `dataExtractionRules` que excluyen todos los datos de la copia en la nube y de la transferencia entre teléfonos. El progreso y los ajustes se quedan solo en el dispositivo y se borran al desinstalar | La copia depende del fabricante (Google, Huawei, Samsung) y no se puede garantizar igual en todos; así la política de privacidad y el formulario de Seguridad de los datos son simples y ciertos. Se acepta que al cambiar de teléfono el juego empiece de nuevo | Aprobada el 2026-10-28 (dueño del producto) · se aplica en TD-008 · la vigila `test/architecture/android_backup_test.dart` |
| D-034 | **App visual, sin narración:** la app se entiende mirando. Los sonidos (HU-005) solo acompañan los logros y las interacciones (voltear, pareja, tablero completado, insignia); ninguna voz guía al niño paso a paso ni lee los textos. La accesibilidad para limitación visual la da el lector de pantalla del sistema, con las etiquetas de la app en los 9 idiomas | Decisión del dueño del producto: el juego debe explicarse solo con lo que se ve | Aprobada el 2026-10-28 · descarta HU-018 |
| D-035 | **Dificultad y «Jugar sin tiempo»:** dos ajustes generales de la Zona de Padres, para todos los juegos. La dificultad tiene tres niveles (Fácil, Normal por defecto, Imposible) y cada juego define qué cambia en cada uno; la memoria multiplica sus límites por 3 en Fácil y los divide entre 2 en Imposible. Las ayudas que enseñan la solución (vista previa de la memoria, animación de inicio de Sombras) solo van en Fácil y Normal. «Jugar sin tiempo» quita la barra y la derrota por tiempo en todos los juegos, sin quitar ningún premio; es una **función Premium**: solo la cambia un adulto con Premium (matiz de D-028: la memoria sigue gratis en su contenido, pero este ajuste de padres es de pago). Las restricciones de Premium propias de cada juego (Sombras: el tiempo solo con Premium) no dependen de este ajuste. Al perder Premium, todo ajuste que dependa de él vuelve a su valor por defecto y no se restaura al recuperarlo: decide el adulto. Los premios valen igual en las tres dificultades. Los cambios se aplican en el siguiente tablero | Un mismo juego tiene que servir a niños de 2 a 5 años; el adulto ajusta el reto. Recupera la «dificultad» retirada en HU-005 P1 | Aceptada el 2026-11-04; vigente desde el desarrollo de HU-030 (2026-11-05) |
| D-036 | **Identidad ilustrada en PNG:** el icono de la app, el de la tienda, el logo y los iconos de los juegos son ilustraciones 3D suaves en PNG con transparencia, no vectores. Usan los tonos de la paleta con su volumen; la piel y el pelo del personaje (el niño, personaje de identidad) mantienen su tono natural. El fondo del icono adaptativo y toda la interfaz siguen usando solo los 7 colores de D-032. Se generan desde `docs/brand/fuentes/` con `tool/brand/prepare_brand_images.py` y `flutter_launcher_icons` | La base del dueño es una ilustración 3D generada con IA; convertirla a vectores perdería el estilo. El dorado de HU-002 funciona igual sobre un PNG con transparencia | Vigente desde HU-013 (2026-11-05). Sustituye para la identidad las reglas R1 (vectores) y R4 (solo los 7 colores) de HU-013 |
| D-037 | **La pérdida de logros se aplica al empezar cada juego, nunca en el menú:** al abrir un juego se calcula la pérdida acumulada (D-031) con el reloj del teléfono y se guarda; el menú solo lee lo guardado | Que el menú no haga cálculos por cada juego: evita lentitud y errores en teléfonos de gama baja cuando haya muchos juegos. Consecuencia aceptada: el menú puede mostrar el dorado de antes de la pérdida hasta que se abre ese juego | Decidida el 2026-11-05 al revisar HU-002; aplica a todos los juegos |
| D-038 | **Rondas de dificultad (decidido el 2026-11-10, se implementa con HU-037):** cada juego tiene tres rondas (Fácil, Normal, Imposible) que empiezan por un tutorial sin tiempo ni estrellas. Todos empiezan en Fácil; completar una ronda da su medalla (bronce, plata, oro) y pasa a la siguiente; caer dos veces al tutorial de una ronda baja a la anterior. La ronda se cambia por juego en la Zona de Padres sin perder logros. El dorado se completa con las tres rondas | Reto a la medida de cada niño sin que el adulto tenga que vigilarlo, y medallas que marcan etapas | Sustituirá a D-035 (dificultad general) y cambia D-030 al desarrollarse HU-037 **Sustituida por D-042 (HU-051, 2026-11-17).** |
| D-039 | **Un solo producto Premium, para siempre (decidido el 2026-11-11, HU-006):** Premium es una compra única (`premium`) que incluye todo lo Premium presente y futuro. El precio empieza en 0,99 USD y sube por escalones con el contenido, hasta 2,99 USD; quien ya compró nunca paga más. Nunca se crea un segundo producto que quite algo a quien ya tiene `premium` | Premiar a quien apoya pronto y que el precio siga al valor del contenido | Se implementa con HU-006 |
| D-040 | **Todo gratis durante la prueba cerrada (decidido el 2026-11-12):** mientras dure la prueba cerrada y hasta que se desarrolle el pago (HU-006), todos los juegos son 100 % gratis: todo lo Premium (nivel 8 de Sombras, ronda Reto máximo de «¿Cuál es diferente?», «Jugar sin tiempo») está abierto. Al desarrollar HU-006 y/o terminar la prueba cerrada, los juegos pasan a las reglas de pago ya definidas (D-028, HU-037 P6). En el código es un solo interruptor, `AccessPolicy.everythingFree`, vigilado por un test | Que los testers prueben todo y den su opinión de todo, y no enseñar lo que aún no se puede comprar | Vigente durante la prueba cerrada. Se apaga con HU-006 |
| D-041 | **Zona de Padres en un nivel, con «Guardar» (decidido el 2026-11-12/16, HU-046):** la Zona de Padres es una lista de filas que muestran lo elegido; una opción de un solo interruptor se cambia en la fila y las demás abren su pantalla, que trabaja sobre un borrador y lo aplica con «Guardar» (al salir con cambios se pregunta). Nunca hay un segundo nivel: lo demás va en diálogos. El idioma es la excepción: se aplica al elegirlo. Las pantallas están bajo el mismo control de sesión (1 minuto sin tocar cierra todo y descarta lo no guardado) | Con HU-034, HU-038, HU-031, HU-039 y HU-006, la página única dejaba de caber en el minuto de inactividad; las filas son el patrón de los Ajustes de Android y un borrador evita cambios a medias | Vigente desde HU-046 |
| D-042 | **Ocho rondas, de bronce a diamante (decidido el 2026-11-17, HU-051):** cada juego tiene ocho rondas con el nombre de su medalla (bronce, plata, oro, rubí, esmeralda, zafiro, obsidiana, diamante). El diamante es el antiguo Reto máximo y el bronce, el antiguo Fácil; la dificultad, las ayudas y los tiempos se reparten entre ellas en pasos pequeños (tablas de HU-051, sección 3). El tutorial es el nivel 1 y solo se juega al empezar el juego; cada ronda empieza en su primer nivel con tiempo. Perder dos veces en el primer nivel de una ronda baja un solo escalón. Lo guardado con tres rondas se lee así: Fácil → bronce, Normal → oro, Reto máximo → diamante. Rubí y esmeralda son colores exclusivos de las medallas | Saltos más pequeños, menos frustración al bajar de ronda y más medallas sin hacer la cima más difícil; 8 es el límite en que cada paso se sigue notando | Sustituye a D-038. Vigente desde HU-051 |
| D-043 | **Ediciones especiales (decidido el 2026-11-18, HU-042):** un juego Premium puede tener una edición especial con fechas fijas cada año (día y mes). Mientras dura, el juego está abierto entero y lleva su toque de temporada. Fuera de ella quedan gratis las rondas de bronce y plata, y lo ganado se conserva como logro sujeto a la pérdida de D-031. La fecha del teléfono no basta para abrir una edición: hay que tener en cuenta la fecha más alta vista, con un margen de 2 días, y el fin de soporte de la versión, que es su compilación más 13 meses. Primera edición: Navidad de «Cada vehículo a su casa» (HU-052), del 20 de noviembre al 6 de enero | Probar juegos nuevos gratis sin invitar al niño a comprar y sin que mover el reloj abra juegos que estuvieron gratis | Amplía D-039. Vigente desde HU-042 |
| D-044 | **Rojo y verde del semáforo (decidido el 2026-11-25, HU-056 P2):** el juego «Semáforo» necesita una luz roja y una verde, que no están en la paleta. Se usan el **rubí `#8E1F3B`** y el **esmeralda `#1E7F5C`** de las medallas, **solo en las luces del semáforo** (`TrafficLightView`) además de en la medalla; en ningún otro sitio. No se añade ningún color. La luz encendida se distingue también sin color: por la posición (rojo arriba, verde abajo), el brillo (las apagadas al 20 %) y una forma dentro (una mano en la roja, una flecha en la verde). El icono 3D del juego (pieza 20) lleva su verde encendido más luminoso: es una ilustración, como las demás de D-036. |

---

## 9. Deuda técnica y riesgos conocidos

| Tema | Impacto | Acción propuesta |
|---|---|---|
| `hive_ce_generator` admite `analyzer` < 14.5.0 | Al actualizar Flutter o Dart, `pub` podría no encontrar una combinación compatible | Revisarlo en el mismo PR que actualice Flutter (local y CI) |
| `isPremium` se guarda pero no se lee | El candado Premium aún no existe | Implementar con HU-006 y los juegos 2 y 3 (HU-007, HU-008); nunca en el juego de memoria (D-028) |
| Versión de Flutter fijada en dos sitios (local y `ci.yml`) | Si solo se actualiza una, los resultados de local y del CI pueden diferir | Actualizarlas en el mismo PR (TD-001, C2) |
| Sin carpeta `ios/` | No hay build para iOS | Ejecutar `flutter create --platforms=ios .` cuando se decida |

---

## 10. Próximos hitos hacia el MVP

Orden propuesto, sujeto a revisión:

1. **Cierre de la beta técnica:** CI, migración a `hive_ce` y keystore de release.
2. **Juego de memoria completo y 100 % gratuito (D-028):** HU-001.
3. **Zona de Padres (Gatekeeper):** desafío para adultos, ajustes de sonido y dificultad.
4. **Google Play Billing:** pago único y restauración de la compra.
5. **Módulos 2 y 3:** Shadow Matching y Clasificación por tamaño.
