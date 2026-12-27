# Publicación en Google Play

Todo lo que se rellena en Play Console se guarda también aquí, para que no dependa de la memoria ni de una sola persona (HU-014 R7). La historia completa está en [HU-014](../hu/HU-014-primera-publicacion-google-play.md).

## Cuenta y datos fijos

| Dato | Valor |
|---|---|
| Cuenta de Play Console | Personal, del dueño (creada el 2026-11-06). El correo de la cuenta es privado |
| Correo de contacto público (ficha y política) | `toddler.logic.app@outlook.com` |
| Política de privacidad | `https://joxelito950.github.io/ZeroFriction_KidsLearning/privacy/` |
| Paquete | `com.zerofriction.toddler_logic` |

## Configurar Play Console y abrir la prueba cerrada

Orden recomendado. Lo que necesita el AAB firmado o la clave solo lo hace el dueño.

1. **Verificar la cuenta:** identidad (documento oficial) y teléfono Android con la app Play Console. Google tarda unos días; mientras tanto se puede avanzar.
2. **Nombre de desarrollador:** es público en la ficha. Mejor uno de marca (por ejemplo, «ZeroFriction») que el usuario de la cuenta.
3. **Crear la app:** nombre «ToddlerLogic: memoria», idioma por defecto español (es-419), tipo *App*, *Gratis*. Aceptar las declaraciones.
4. **Configurar la app** (menú *Política y programas › Contenido de la app*), con las respuestas de la sección 5 de [HU-014](../hu/HU-014-primera-publicacion-google-play.md):
   - Política de privacidad: la URL de arriba.
   - Acceso a la app: «Toda la funcionalidad está disponible sin restricciones», con la nota para el revisor de [ficha.md](ficha.md).
   - Anuncios: no contiene anuncios.
   - Clasificación de contenido: cuestionario IARC (sin violencia, sin compras, sin interacción entre usuarios).
   - Público objetivo: 5 años o menos y 6–8 años. Esto activa la política de **Familias**.
   - Seguridad de los datos: no recoge ni comparte datos. **Con la `1.0.0` (biblioteca de pagos, todo gratis):** sigue igual, porque la app no envía nada; si el formulario pregunta por los permisos de red, responder que solo los usa la biblioteca de Google Play para el futuro pago único. Al publicar el pago, ver [pago.md](pago.md) §3.
   - Apps gubernamentales, financieras, de salud, noticias: no.
5. **Ficha de la tienda:** textos, icono, gráfico destacado y capturas de [ficha.md](ficha.md), en español y en inglés.
6. **Play App Signing:** aceptarlo al subir el primer AAB (TD-003).
7. **Prueba cerrada:** *Pruebas › Prueba cerrada › Crear canal*. Lista de testers (correos de Google o un Grupo de Google), países, y subir el AAB generado con los pasos de abajo. Enviar a revisión.
8. **Invitar a los testers** con el enlace de participación. Necesitan **12 o más** durante **14 días seguidos**; conviene invitar a 15.
9. A los 14 días, **solicitar el acceso a producción** (entrega 5).

## Ficha de la tienda

Textos, imágenes y notas para el revisor: [ficha.md](ficha.md).

## Generar un AAB para subir

Requisitos: la clave de subida y `android/key.properties` en tu equipo ([TD-003](../td/TD-003-firma-release.md), sección 7).

1. **Comprueba la política de privacidad:** `docs/privacy/` no tiene marcadores pendientes (`[CORREO PENDIENTE]`) y está publicada en GitHub Pages con el mismo texto que la app.
2. **Sube la versión** en `pubspec.yaml`. El número tras `+` es el `versionCode`: tiene que ser mayor que el de cualquier AAB subido antes, aunque sea a una prueba. La prueba cerrada usa `1.0.0-rc.N` y producción `1.0.0` (HU-014 R1).
3. **Pasa la checklist** de la sección 5 de la especificación (`flutter analyze`, `flutter test --coverage`, `dart run tool/coverage_check.dart`).
4. **Compila:**
   ```powershell
   flutter build appbundle --release
   ```
5. **Comprueba que no hay permisos** (R3). El CI también lo hace en cada PR:
   ```powershell
   dart run tool/check_release_permissions.dart
   ```
6. **Comprueba la firma** (R2). Falla si el AAB está firmado con la clave de debug o con otra que no sea la de subida:
   ```powershell
   dart run tool/check_upload_signature.dart
   ```
7. Sube `build/app/outputs/bundle/release/app-release.aab` a Play Console.

## Acceso a producción

Checklist y respuestas para pedirlo al terminar la prueba cerrada: [produccion.md](produccion.md).

## Crear el producto `premium` (HU-006)

Comprobado con la documentación de Google el 2026-12-11.

**Hecho el 2026-12-27:** el producto `premium` está creado y **activo** en Play Console, con el icono [premium-icon.png](premium-icon.png). La app aún no lo usa: sigue «todo gratis» (D-040).

1. **Antes:** el perfil de pagos (Configuración → Perfil de pagos) y una versión con la biblioteca de pagos subida a algún canal: la `1.0.0-rc.10` en la **prueba interna**. Sin esa versión, Play Console no deja crear productos.
2. Monetizar con Play → Productos → **Productos únicos** → **Crear producto único**.
3. **ID del producto: `premium`** (en minúsculas; no se puede cambiar ni reutilizar, y la app lo busca así). Nombre: `Premium`. Descripción (200 caracteres como máximo): «Un único pago. Desbloquea las rondas avanzadas de los juegos, «Jugar sin tiempo» y los juegos Premium que lleguen después.» En inglés: «One-time payment. Unlocks the advanced rounds of the games, «Play without time» and the Premium games still to come.»
4. Impuestos y cumplimiento: **contenido digital**.
   - **Icono** (opcional; PNG de 32 bits, 1:1, de 512 a 1080 px, sin texto, promociones ni elementos de marca): [premium-icon.png](premium-icon.png), un diamante con dos estrellas en el estilo 3D de los iconos de los juegos, a 1024 × 1024 px (a 1080 justo en el límite, el formulario lo rechazó). Original de 1254 px en [`docs/brand/fuentes/icono-premium-diamante.png`](../brand/fuentes/icono-premium-diamante.png), reducido sin recortar (2026-12-27).
5. **Opción de compra:** ID `compra-unica` (también permanente), tipo **Comprar**, una unidad por compra. Si aparece «compatible con versiones anteriores», dejarla marcada (la app usa Play Billing 9.1, no la necesita).
6. **Precio:** Definir precios → Edición masiva → todos los países → **2,99 USD** → Aplicar. Disponible en todos los países.
7. **Activar.** En borrador la app no lo ve; puede tardar unas horas en servirse.
8. **Probadores de licencias:** Configuración de la cuenta → Configuración de apps de Play → Configuración de monetización → **Prueba de licencias**: lista de correos (la cuenta del moto g55 y quien pruebe). Compran sin cobro real; quien no esté en la lista **paga de verdad**, aunque esté en un canal de prueba.

## Versiones subidas

| Fecha | Versión | `versionCode` | Pista | Notas |
|---|---|---|---|---|
| 2026-11-09 | `1.0.0-rc.2` | 3 | Prueba interna | Primera subida. Juego de memoria con dificultad y vista previa (HU-030), tiempo diario y descanso (HU-009), identidad visual (HU-013), dorado líquido y pérdida de estrellas (HU-002, HU-016), textos revisados en español e inglés (TD-011). AAB de 49,6 MB, sin permisos y firmado con la clave de subida (comprobado con los dos scripts) |
| 2026-11-10 | `1.0.0-rc.3` | 4 | Prueba interna (preparada, por subir) | Sombras sin pago, 7 niveles sin tiempo (HU-007); enviar comentarios desde la Zona de padres (HU-032); política de privacidad con la sección «Comentarios». Notas de la versión en [ficha.md](ficha.md) |
| 2026-11-12 | `1.0.0-rc.4` | 5 | Prueba (preparada, por subir) | Tercer juego «¿Cuál es diferente?» (HU-025); rondas Fácil, Normal y Reto máximo con medallas (HU-037); sonidos suaves (HU-005); todo gratis durante la prueba (D-040). Pedir a los testers que **borren los datos** antes de probarla. Notas de la versión en [ficha.md](ficha.md) |
| 2026-11-17 | `1.0.0-rc.5` | 6 | Prueba cerrada (publicada el 2026-11-18) | Ocho rondas con medallas de bronce a diamante (HU-051), medallas que se distinguen (HU-048), el niño de la identidad celebrando, invitando y descansando (HU-049), la sombra se ve al arrastrar en Sombras (HU-050), Zona de Padres por filas con «Guardar» (HU-046), historial diario para «Su progreso» (HU-034), mano propia en el tutorial y salida directa en el descanso, traducciones revisadas (v2). **No hace falta borrar los datos**: el progreso de la `rc.4` se convierte solo (Fácil → bronce, Normal → oro, Reto máximo → diamante). Notas de la versión en [ficha.md](ficha.md) |
| 2026-11-19 | `1.0.0-rc.6` | 7 | Prueba cerrada (subida el 2026-11-19, etiqueta `v1.0.0-rc.6`; Play: 10,5 MB para instalar, 1,67 MB para actualizar) | Cuarto juego «A su sitio» (HU-052) con su edición de Navidad del 20 de noviembre al 6 de enero (HU-042): trineo, regalos y árbol; menú en cuadrícula (HU-023) con «Nuevo» (HU-041); la ronda en cada juego y «Su progreso» más claro (HU-034); medallas sin cinta (HU-048). **No hace falta borrar los datos.** Notas de la versión en [ficha.md](ficha.md) |
| 2026-11-23 | `1.0.0-rc.7` | 8 | Prueba cerrada (subida el 2026-11-24, etiqueta `v1.0.0-rc.7`) | Actividades sin pantallas (HU-047): 24 ideas en español e inglés, buscador e idea del día; hora de dormir y siestas con media hora de preparación (HU-038); «Cómo juega»: tocar o arrastrar y mano izquierda (HU-039, HU-031); movimientos en los cuatro juegos. **No hace falta borrar los datos.** Notas de la versión en [ficha.md](ficha.md) |
| 2026-11-27 | `1.0.0-rc.8` | 9 | Prueba cerrada (publicada, confirmado el 2026-11-29; etiqueta `v1.0.0-rc.8`) | Quinto juego «Clasificar» (HU-027): por color, por tamaño y por los dos, con cestas de mimbre ilustradas; en Sombras, desde la ronda esmeralda, una sombra en espejo por tablero (HU-040 entrega 1); motor de parejas para Opuestos (HU-036 entrega 1, sin cambios visibles); la bandeja de «Clasificar» y de Sombras ya no se sale de su sitio en horizontal. **No hace falta borrar los datos.** Notas de la versión en [ficha.md](ficha.md) |
| 2026-11-30 | `1.0.0-rc.9` | 10 | Prueba cerrada (preparada, por subir) | Sexto juego «Opuestos» (HU-036) y séptimo «¿Cuántos hay?» (HU-026), sobre el mismo motor de parejas a la vista; las 24 actividades sin pantallas en los 9 idiomas (HU-047); el menú hace sitio a siete juegos (logo menor, tarjetas desde 84 dp, nombres que no se parten); textos de Brasil en portugués. **No hace falta borrar los datos.** Notas de la versión en [ficha.md](ficha.md) |
| 2026-12-11 | `1.0.0-rc.10` | 11 | **Prueba interna** (preparada, por subir) | Incluye la biblioteca de Google Play Billing (HU-006 entregas 1 y 2) para que Play Console deje crear el producto `premium`. **Todo sigue gratis** (D-040): la app ni se conecta a la tienda. Declara `BILLING`, `INTERNET` y `ACCESS_NETWORK_STATE` (los añade la biblioteca), por eso va solo a la prueba interna y no a la cerrada ni a producción hasta que la política lo explique. Notas en [ficha.md](ficha.md) |
| 2026-12-15 | `1.0.0` | 12 | **Producción** (publicada el 2026-12-19) | Sale de `develop` (decisión del dueño del 2026-12-15): lo de la `rc.10` más la sección «Premium» de fundadores (HU-006), **todo gratis** y sin conectarse a la tienda. Declara `BILLING`, `INTERNET` y `ACCESS_NETWORK_STATE` (biblioteca de pagos), explicados en la política del 2026-12-15, ahora en los **9 idiomas** en la app y en GitHub Pages. **Ficha en los 9 idiomas** (pt-BR, de-DE, fr-FR, it-IT, ja-JP, ko-KR y ar, además de es-419 y en-US). Antes de enviarla: revisar el formulario de seguridad de los datos (ver abajo). Notas en [ficha.md](ficha.md). La versión anterior, del contenido de la `rc.9`, queda en la rama `release/1.0.0` (copia en `release/1.0.0-rc9-base`) |
| 2026-12-27 | `1.1.0` | 13 | **Producción** (subida el 2026-12-27, en revisión) | Sale de `develop` (igual a `main`): el **Semáforo**, octavo juego (HU-056, entregas 1 a 3), y **100 actividades sin pantallas** (HU-047). Sigue **todo gratis** (D-040) y sin conectarse a la tienda: mismos permisos y misma política que la `1.0.0`. Ficha en los 9 idiomas: ocho juegos y 100 actividades. Notas en [ficha.md](ficha.md) |
