# HU-006 · Pago único (Premium) con Google Play Billing y restauración

| | |
|---|---|
| **Estado** | **En curso (2026-12-02)**: entregas 1 y 2 hechas (dominio con tienda falsa; Google Play con `in_app_purchase`). Decidido el 2026-12-01: **fundadores** (P13) y **salida a 2,99 USD** (P1). Antes: «Lista» el 2026-11-11 |
| **Épica** | E3 · Premium y monetización |
| **Prioridad** | P2: sin ella, todo lo Premium queda bloqueado en la versión publicada |
| **Tamaño** | L (estimación: 1–1,5 semanas, sin contar la espera de Google para probar compras) |
| **Depende de** | HU-004 (Zona de Padres, hecha), TD-003 (firma, hecha) y HU-014 (la app tiene que estar subida a un canal de prueba para que Google Play deje probar compras) |

## 1. Historia

**Como** madre, padre o adulto a cargo,
**quiero** desbloquear Premium con un solo pago y recuperarlo si cambio de teléfono,
**para** que mi hijo tenga todo el contenido sin suscripciones, sin anuncios y sin que él pueda comprar nada.

## 2. Situación actual

- `UserProfile.isPremium` existe desde la versión 0.0.1, pero nada lo cambia: en las versiones publicadas es siempre `false`.
- Ya dependen de Premium: el ajuste «Jugar sin tiempo» (HU-030 R4, gratuito de ver, Premium para cambiar) y, cuando se desarrolle, Sombras: tiempo, nivel 8, 3.ª estrella, dorado al 100 % y medalla (HU-007, D-028).
- Al perder Premium, los ajustes Premium vuelven a su valor por defecto (HU-030 R11).
- El juego de memoria es 100 % gratuito (D-028).
- D-017 ya prevé Google Play Billing y el permiso `com.android.vending.BILLING`, la única excepción a «cero permisos» (SPECIFICATION 4.4).
- La política de privacidad dice que la app no tiene compras y que se actualizará antes de añadirlas.

## 3. Comportamiento propuesto

| # | Regla |
|---|---|
| R1 | **Un único producto** no consumible, «Premium» (P2), comprado una vez y para siempre. Sin suscripciones ni compras dentro de los juegos. |
| R2 | **La compra solo existe en la Zona de Padres**, tras el control para adultos (D-029, política de Familias). Ni el menú ni los juegos muestran precios, botones de compra ni invitaciones a comprar; el candado del nivel 8 de Sombras es solo informativo (HU-007 R11). |
| R3 | **Sección «Premium»** en la Zona de Padres: qué incluye (lista corta, P3), el **precio que da Google Play** en la moneda del teléfono, el botón «Desbloquear Premium» y «Restaurar compra». Con Premium, la sección dice «Premium activo» y no muestra el botón de compra. |
| R4 | **El pago lo gestiona Google Play** (su hoja de pago). La app no ve ni guarda datos de pago. |
| R5 | **Restaurar:** al abrir la app, y con el botón «Restaurar compra», se consulta a Google Play qué compras tiene la cuenta; si está Premium, se activa. Así funciona en un teléfono nuevo sin copia de seguridad (D-033). |
| R6 | **Sin conexión:** se usa el último estado guardado (`UserProfile.isPremium`). Se vuelve a comprobar cuando haya conexión. |
| R7 | **Reembolso o compra anulada:** si Google Play deja de devolver la compra, Premium se desactiva y los ajustes Premium vuelven a su valor por defecto (HU-030 R11). |
| R8 | **Compras pendientes** (pago en efectivo o tarjeta que tarda): la sección muestra «Compra pendiente» con un texto tranquilo; Premium se activa cuando Google la confirme. |
| R9 | La app **confirma** (`acknowledge`) cada compra al recibirla; si no, Google la reembolsa a los 3 días. |
| R10 | **Las compras van detrás de una interfaz** (`IPremiumStore`): la de Google Play ahora; otras tiendas después (HU-015) sin tocar el resto de la app. |
| R11 | **Solo en compilaciones de depuración**, un interruptor «Premium (depuración)» en la Zona de Padres permite probar todo lo Premium sin pagar (HU-007 P10). Un test de arquitectura impide que llegue al *release*. |
| R12 | Errores (sin conexión con Google Play, cancelación): mensaje breve y amable, sin rojo, y la sección sigue usable. Cancelar no es un error. |

## 4. Encaje con lo ya decidido

| Decisión | Impacto |
|---|---|
| D-017 | Se implementa: permiso `BILLING`, añadido a la lista permitida de `tool/check_release_permissions.dart` y justificado en la sección 8 |
| D-028 | Premium solo desbloquea contenido de los juegos siguientes y ajustes de padres; la memoria sigue gratis |
| D-029 | La compra queda tras el desafío para adultos (R2) |
| D-033 | Sin copia de seguridad: la restauración viene de Google Play (R5) |
| HU-030 R4, R11 | «Jugar sin tiempo» se puede cambiar con Premium; al perderlo se reinicia (R7) |
| HU-014 | La política de privacidad y el formulario de seguridad de los datos se actualizan antes de publicar las compras (P7). La ficha deja de decir «sin compras» |
| HU-015 | Las otras tiendas usan la misma interfaz (R10) |

## 5. Criterios de aceptación (borrador)

1. **Dado** el menú y los juegos, **entonces** no hay precios, botones ni enlaces de compra.
2. **Dado** la Zona de Padres sin Premium, **entonces** veo qué incluye Premium, su precio en mi moneda y «Desbloquear Premium».
3. **Dado** que compro y Google Play confirma, **entonces** Premium se activa al instante, se guarda y la sección dice «Premium activo».
4. **Dado** que cancelo la hoja de pago, **entonces** no pasa nada y no veo ningún error.
5. **Dado** un teléfono nuevo con la misma cuenta de Google, **cuando** abro la app o toco «Restaurar compra», **entonces** Premium se activa.
6. **Dado** que la compra se reembolsa, **cuando** abro la app con conexión, **entonces** Premium se desactiva y «Jugar sin tiempo» vuelve a su valor por defecto.
7. **Dado** que no hay conexión, **entonces** la app usa el último estado guardado.
8. **Dado** una compra pendiente, **entonces** la sección lo dice y Premium se activa cuando se confirme.
9. **Dado** el *release*, **entonces** solo declara el permiso `BILLING` (CI) y no incluye el interruptor de depuración (test de arquitectura).

## 6. Impacto técnico previsto

| Área | Cambio |
|---|---|
| Dependencias | `in_app_purchase` (plugin oficial de Flutter para Google Play Billing) |
| Dominio | `IPremiumStore` (consultar productos, comprar, restaurar, flujo de compras) y `PremiumState` (no comprado, pendiente, activo) |
| Datos | `GooglePlayPremiumStore` sobre `in_app_purchase`; un `FakePremiumStore` para tests y para depuración |
| Estado | `PremiumCubit` en la raíz de la app: escucha las compras, confirma, guarda `isPremium` y aplica HU-030 R11 al perderlo |
| Presentación | Sección «Premium» en la Zona de Padres; interruptor de depuración (R11) |
| Android | Permiso `BILLING` en el manifiesto fusionado; `check_release_permissions` lo admite |
| Catálogo | Unas 12 claves en los 9 idiomas |
| Documentación | Política de privacidad (pagos por Google Play), formulario de seguridad de los datos, ficha |
| Tests | Cubit con la tienda falsa (compra, pendiente, cancelación, restauración, reembolso, sin conexión), sección, permisos, arquitectura |

## 7. Cómo se prueba de verdad

Google Play solo deja probar compras con una versión subida a un canal (la prueba cerrada de HU-014 sirve) y con **probadores de licencias** dados de alta en Play Console: compran con tarjetas de prueba sin cobro real. Hasta entonces, todo se prueba con la tienda falsa y el interruptor de depuración.

## 8. Preguntas abiertas

| # | Pregunta | Recomendación | Bloquea |
|---|---|---|---|
| P1 | ¿Precio? | ✅ Decidido (2026-11-11): **precio que sube con el contenido.** Las primeras versiones, con 1 o 2 juegos con parte Premium, a **1 USD** (en Google Play, 0,99 USD); sube por escalones a medida que lleguen juegos, **hasta 3 USD** (2,99). Quien compra antes **conserva Premium completo sin pagar más**, incluidos los juegos que lleguen: es el premio por apoyar pronto. Escalones en P11 | — |
| P2 | ¿Identificador del producto? | `premium` (no se puede cambiar una vez creado en Play Console) | No |
| P3 | ¿Qué se anuncia que incluye? | ✅ Decidido (2026-11-11): se anuncia con la frase neutra «Un único pago. Incluye los juegos Premium que lleguen después», sin nombres de juegos futuros (sección 11) | — |
| P4 | ¿Prueba gratis de Premium? Google Play no tiene pruebas para pagos únicos; la idea anterior de desbloquear Premium viendo anuncios se aparcó (anuncios en una app infantil complican la política de Familias) | **No en esta historia.** Lo gratis ya es una muestra completa (D-028) | No |
| P5 | ¿Se desarrolla antes de abrir la prueba cerrada? | **No:** la prueba cerrada empieza con la app gratis; HU-006 llega como actualización durante la prueba o después. Así no se retrasan los 14 días | No |
| P6 | ¿Interruptor de depuración (R11) aquí o en HU-007? | **Aquí**, como parte de la interfaz `IPremiumStore` (tienda falsa); HU-007 lo usa | No |
| P7 | ¿Cuándo se actualizan la política y el formulario de datos? | En el mismo PR, antes de subir la versión con compras | No |
| P8 | ¿Verificación de compras en un servidor? | **No:** la app no tiene servidor (local-first). Se acepta el riesgo de piratería; la verificación la hace Google Play en el teléfono | No |

## 9. Fuera de alcance

- Suscripciones, compras consumibles y anuncios.
- Pagos fuera de Google Play (HU-015).
- Un servidor propio para verificar compras.
- Compartir Premium con la familia (Google Play Family Library) — se puede valorar después.

## 10. Avance del refinamiento (2026-11-10, sin respuestas del dueño)

### 10.1 Depende de HU-037

HU-037 (rondas de dificultad y medallas) cambia **qué es Premium** (su P6): la recomendación allí es gratis la ronda Fácil completa, con su bronce, y Premium las rondas Normal e Imposible, con plata y oro. Esto sustituiría lo de P3 («tiempo, nivel 8, 3.ª estrella y medalla de Sombras»). **Propuesta:** cerrar HU-037 P6 antes que P3 de esta historia.

### 10.2 Lo que hay que preparar en Play Console (lo hace el dueño, una vez)

1. **Perfil de pagos** (cuenta de comerciante) en *Configuración › Perfil de pagos*: datos fiscales y cuenta bancaria. Sin él no se pueden crear productos de pago.
2. Cambiar en *Contenido de la app* y en la ficha: «Contiene compras en la aplicación» (Google lo marca solo al crear el producto) y repetir la **clasificación del contenido** (pregunta de compras digitales).
3. Crear el **producto** `premium` en *Monetizar › Productos › Productos de compra única* con su precio base (P1). El identificador no se puede cambiar después (P2).
4. Dar de alta a los **probadores de licencias** (los correos de los testers) en *Configuración › Prueba de licencias*: compran sin cobro real.

### 10.3 Lo que hay que comprobar al desarrollar

- **Permisos:** `in_app_purchase` añade `com.android.vending.BILLING`. Se mide en el PR si añade alguno más; `check_release_permissions` admitirá solo ese.
- **Seguridad de los datos:** la biblioteca de Google Play Billing comunica la compra a Google Play. Hay que revisar la guía de Google para esa biblioteca y, si lo pide, declarar «Historial de compras» como dato recogido para «Funcionalidad de la app». La app sigue sin servidor (P8).
- **Política de privacidad:** sección «Compras» con el texto definitivo (hoy dice que no hay compras).
- **Familias:** la compra solo tras el desafío de adultos (R2), sin mensajes que inviten al niño a comprar.

### 10.4 Entregas propuestas

| # | Entrega | Contenido |
|---|---|---|
| 1 | Dominio y tienda falsa | `IPremiumStore`, `PremiumState`, `FakePremiumStore`, `PremiumCubit` (compra, pendiente, cancelación, restauración, reembolso, sin conexión) y el interruptor de depuración (R11) con su test de arquitectura |
| 2 | Google Play | `GooglePlayPremiumStore` sobre `in_app_purchase`, confirmación (`acknowledge`), restauración al arrancar, permisos |
| 3 | Zona de Padres y textos | Sección «Premium» (R3), precio de Google Play, mensajes de error amables, 9 idiomas, política, ficha y formulario de datos |
| 4 | Prueba real | Versión en la prueba interna con probadores de licencias: comprar, cancelar, reembolsar y restaurar en el moto g55 |

### 10.5 Preguntas nuevas

| # | Pregunta | Recomendación | Bloquea |
|---|---|---|---|
| P9 | ¿Se permite compartir Premium con la familia (Google Play Family Library)? | **Sí, más adelante:** es un interruptor en Play Console y encaja con hermanos (HU-033). No en la primera versión | No |
| P10 | ¿El precio se ajusta por país o se deja la conversión automática de Google? | **Automática** al principio; revisar después con los datos de la consola | No |

## 11. Cambio por la decisión de HU-037 P6 (2026-11-10)

Qué es Premium ya no es una lista fija: **cada juego decide** (HU-037 P6). Con eso, la respuesta a P3 queda casi hecha:

> **Premium incluye:** «Jugar sin tiempo» en todos los juegos; el nivel más difícil de cada ronda de Sombras; la mitad del juego «¿Cuál es diferente?»; y los juegos completos que lleguen (con ediciones especiales gratis por un tiempo, HU-042).

Lo único que falta decidir de P3 es **cómo se anuncia** en la Zona de Padres y en la ficha sin prometer juegos concretos con fecha. **Recomendación:** la frase de arriba sin nombres de juegos futuros («y los juegos nuevos que lleguen»). P1 (precio) sigue abierta.

## 12. Precio por escalones (decidido el 2026-11-11, P1)

### 12.1 ¿Se puede cambiar el precio después?

**Sí.** El precio de un producto de Google Play se cambia cuando se quiera en Play Console, sin publicar una versión nueva de la app. El cambio vale para las compras **nuevas**; quien ya compró **no paga nada más** y sigue teniendo el producto, porque Premium es un producto de **compra única**: queda asociado a su cuenta de Google para siempre y se restaura en otro teléfono (R5).

Lo que **no** se puede cambiar es el **identificador** del producto (`premium`, P2).

### 12.2 Cómo se cumple «quien compra pronto lo conserva todo»

Basta con **no crear nunca un segundo producto**: todo lo Premium presente y futuro cuelga del mismo `premium`. Si algún día se vendiera algo aparte (por ejemplo, un paquete de temporada, HU-042), sería un producto distinto y **nunca** quitaría nada a quien ya tiene `premium`. Se anota como decisión D-039.

### 12.3 Escalones propuestos

| Momento | Juegos con parte Premium | Precio base |
|---|---|---|
| Primera versión con compras | Sombras (nivel 8) y «Jugar sin tiempo» | **0,99 USD** |
| Con «¿Cuál es diferente?» (HU-025) | 2 | 0,99 USD |
| Con el primer juego 100 % Premium | 3 | **1,99 USD** |
| Con 5 o más juegos con parte Premium | 5+ | **2,99 USD** (tope) |

Google Play convierte el precio base a cada país; se puede ajustar país por país (P10).

### 12.4 Cuidados al comunicarlo

- **No prometer subidas con fecha** ni usar frases de urgencia («¡compra antes de que suba!»): la política de Familias y las normas de consumo las tratan como presión de venta, y más en una app infantil. Se puede decir, en la Zona de Padres y en la ficha, algo neutro: «Un único pago. Incluye los juegos Premium que lleguen después».
- Las **notas de la versión** que suban el precio no lo mencionan; el precio nuevo lo muestra Google Play.
- Antes de cada subida, comprobar que el contenido Premium de verdad ha crecido (el escalón va con los juegos, no con el calendario).

### 12.5 Preguntas

| # | Pregunta | Recomendación | Bloquea |
|---|---|---|---|
| P11 | ¿Los escalones de la tabla 12.3? | ✅ Decidido (2026-11-11): los escalones de la tabla 12.3 | — |
| P12 | ¿Se dice en la app que el precio irá subiendo? | ✅ Decidido (2026-11-11): la app no dice que el precio irá subiendo | — |

## 13. Cuándo se desarrolla (decidido el 2026-11-11)

El dueño prefiere **publicar el tercer juego (HU-025) antes del pago**. Así la primera versión con compras ya ofrece Premium en dos juegos (Sombras y «¿Cuál es diferente?») por 0,99 USD (tabla 12.3). Hasta entonces, lo Premium de cada juego queda oculto o en bucle gratuito, como Sombras hoy.

## 14. Todo gratis durante la prueba cerrada (D-040, 2026-11-12)

Mientras dure la prueba cerrada y hasta desarrollar esta historia, **todo lo Premium está abierto para todos** (`AccessPolicy.everythingFree = true`). Al desarrollar HU-006 (o al terminar la prueba, si llega antes) hay que:

1. Poner `AccessPolicy.everythingFree` a `false` y cambiar `test/presentation/access_policy_test.dart`, que vigila el valor.
2. Revisar la ficha de la tienda y las notas de la versión: lo que hoy se ve gratis pasa a ser Premium.
3. Contar en la Zona de Padres qué deja de estar abierto, con un texto tranquilo, sin presionar a comprar.

## 15. Decisiones del 2026-12-01

| # | Pregunta | Decisión |
|---|---|---|
| P1 | ¿Precio de salida? | ✅ **2,99 USD desde el principio** (el tope de la tabla 12.3): la app ya tiene 6 juegos con parte Premium. Sin escalones por ahora |
| P13 | ¿Qué pasa con quien ya usaba la app antes del pago (testers y quien instale la `1.0.0` gratis)? | ✅ **Fundadores:** conservan Premium en ese teléfono sin pagar ni canjear códigos. Lo pierden si borran los datos, desinstalan o cambian de teléfono (sin copia de seguridad, D-033) |

**Cómo se reconoce a un fundador:** el perfil guardado tiene un campo nuevo (`founder`, índice 7 de Hive). Un perfil guardado por una versión anterior, **o por cualquier versión mientras todo es gratis (D-040)**, no lo tiene, y eso lo hace fundador. Solo la versión que publique el pago guarda «no fundador» en los perfiles nuevos. Así, aunque este código salga antes en una versión gratis (la `1.0.0`), quien la instale también será fundador. Cualquiera que haya abierto la app antes tiene perfil, porque el primer arranque guarda el idioma (HU-011). Quien la instaló pero nunca la abrió no tiene perfil y no se le puede reconocer.

**Fundadores y tienda:** su Premium no depende de Google Play: un reembolso o «Restaurar compra» no se lo quitan, y no se les ofrece comprar.

### 15.1 Entrega 1, hecha el 2026-12-01 (`feature/hu-006-1-premium-domain`)

- **Dominio** (`lib/domain/premium/premium_store.dart`): `IPremiumStore` (precio, «¿tiene la compra?», comprar y los resultados), `PremiumOwnership` (comprado, pendiente, no comprado, sin conexión) y `PurchaseResult` (comprado, pendiente, cancelado, fallido); `premiumProductId = 'premium'` (P2).
- **Tienda falsa** (`lib/data/premium/fake_premium_store.dart`) para los tests y la depuración (R11).
- **`PremiumCubit`:** lo guardado primero (sin conexión vale) y después la tienda; comprar, pendiente que se confirma, cancelar sin aviso, fallo con aviso amable, restaurar con su respuesta, y el reembolso que quita Premium y devuelve «Jugar sin tiempo» a su valor por defecto (HU-030 R11).
- **`UserProfile.founder` y `hasPremium`:** los ocho juegos y ajustes usan ya `hasPremium` (compra o fundador). Probado con «todo gratis» apagado: un fundador juega oro en Opuestos; un usuario nuevo, plata.
- **«Todo gratis» (D-040) sigue encendido** hasta la versión que publique el pago.
- **Siguen:** entrega 2 (Google Play con `in_app_purchase`, confirmación de compras, permiso `BILLING`), entrega 3 (sección «Premium» en la Zona de Padres, 9 idiomas, política, ficha, formulario de datos y el interruptor de depuración) y entrega 4 (prueba real con probadores de licencias).
- **Pendiente del dueño en Play Console** (sección 10.2): el **perfil de pagos** (lo más lento), el producto `premium` a 2,99 USD y los probadores de licencias.

### 15.2 Entrega 2, hecha el 2026-12-02 (`feature/hu-006-2-google-play`)

- **`GooglePlayPremiumStore`** (`lib/data/premium/`), sobre `in_app_purchase` 3.3 (`in_app_purchase_android` 0.5): el precio de Google Play en la moneda del teléfono; la compra como pago único no consumible; cada compra se confirma al recibirla (`completePurchase`, R9); «¿tiene la compra?» con `queryPastPurchases` (restaurar en otro teléfono, R5, y notar un reembolso, R7); sin Google Play o sin el producto creado, sin precio y la compra cuenta como fallo, nunca como cierre de la app.
- **En la app:** `ToddlerLogicApp` recibe la tienda; el `PremiumCubit` arranca con ella. **Mientras todo es gratis (D-040), `main.dart` no crea la tienda**: las versiones gratis ni se conectan a Google Play Billing.
- **Permisos (medido el 2026-12-02):** la biblioteca de Google Play Billing añade `com.android.vending.BILLING` **y también `android.permission.INTERNET` y `android.permission.ACCESS_NETWORK_STATE`**. Son permisos normales (Android no los pide al usuario). `tool/check_release_permissions.dart` admite esos tres y nada más. Quitarlos a la fuerza podría romper las compras.
  - **Consecuencia para la entrega 3:** la política de privacidad, la ficha y el formulario de seguridad de los datos dejan de poder decir «sin internet»: la app solo se conecta a Google Play para la compra.
  - **Consecuencia para la `1.0.0`:** debe salir del contenido de la `rc.9` (`main` y la etiqueta `v1.0.0-rc.9`), no de `develop` con esta entrega, para no publicar estos permisos antes de explicarlos.
- **Tests:** la tienda con un `InAppPurchase` simulado (precio, sin producto, compra, confirmación de cada compra, pendiente, cancelación, error, «¿tiene la compra?» con y sin conexión), la conexión en la raíz de la app y los permisos.
- **Sigue:** la entrega 3 (sección «Premium» en la Zona de Padres, 9 idiomas, política, ficha, formulario de datos e interruptor de depuración) y la 4 (prueba real con probadores de licencias, cuando exista el producto `premium` en Play Console).

### 15.3 Entrega 3, hecha el 2026-12-14 (`feature/hu-006-3-premium-section`)

- **Fila «Premium» en la Zona de Padres** (después de «Juegos»), solo cuando hay pagos (existe el `PremiumCubit`): mientras todo es gratis (D-040) no aparece. Su resumen dice el precio de Google Play, «Activo», «Fundador» o «Pago pendiente».
- **Página «Premium»** (`lib/presentation/widgets/parents_premium_section.dart`, R3): qué incluye, armado con los nombres reales de juegos, rondas y ajustes (rondas de oro a diamante en los cuatro juegos nuevos, el nivel 8 de Sombras, desde esmeralda en «¿Cuál es diferente?» y «Jugar sin tiempo»); que no se pierde nada de lo ganado; «Desbloquear Premium · precio» (sin precio si Google Play no responde); «Restaurar compra»; la nota de que el pago lo hace Google Play. Con Premium: «Premium está activo»; fundador: un agradecimiento, sin comprar ni restaurar; pago pendiente: lo dice en lugar del botón (R8). Avisos amables: sin Google Play, fallo, compra restaurada, nada que restaurar.
- **24 textos nuevos en los 9 idiomas.**
- **Interruptor de depuración (R11):** `flutter run --dart-define=PREMIUM_DEBUG=true` apaga «todo gratis» y usa la tienda falsa, solo en *debug* (`kDebugMode`). Un test de arquitectura exige que la tienda falsa solo aparezca en `main.dart` junto a `kDebugMode`. La regla de textos fijos admite los nombres de `--dart-define`.
- **Borradores** de la política de privacidad (es y en), la ficha, la nota para el revisor, el formulario de seguridad de los datos y el IARC en [docs/store/pago.md](../store/pago.md). **No se publican** hasta la versión que apague «todo gratis»: la política de la app y de GitHub Pages sigue diciendo «sin internet», que es verdad en las versiones gratis.
- **Sigue:** la entrega 4, la prueba real con probadores de licencias cuando exista el producto `premium` en Play Console (subir la `rc.10` a la prueba interna, crear el producto, añadir probadores) y, después, la versión que publique el pago (orden en [pago.md §4](../store/pago.md)).

### 15.4 La sección «Premium» se ve ya, con todo gratis (2026-12-15, `feature/hu-006-3b-founder-section`)

Pedido del dueño: que la sección exista desde ahora y diga a cada adulto si es fundador.

- **Mientras todo es gratis (D-040), `main.dart` usa `OfflinePremiumStore`:** no se conecta a Google Play ni a nada (sin precio, «¿tiene la compra?» = sin respuesta, nada que comprar). Así el `PremiumCubit` existe y la fila «Premium» aparece en la Zona de Padres sin tocar Google Play Billing.
- **Todos son fundadores** mientras todo es gratis (§15): la fila dice «Activo en este teléfono · fundador» y la página, el agradecimiento con su leyenda: **solo vale en este teléfono; se pierde al borrar los datos de la app, desinstalarla o cambiar de teléfono** (texto ampliado en los 9 idiomas). Sin botones de comprar ni de restaurar.
- **La página muestra qué incluye Premium también a quien ya lo tiene** (antes solo a quien no lo tenía), sin la invitación a comprar.
- Con el pago publicado no cambia nada: `GooglePlayPremiumStore`, botón con el precio y «Restaurar compra» para quien no es fundador.

### 15.5 Entrega 4, en curso desde el 2026-12-27 (`feature/hu-006-4-real-purchase-test`): la prueba real

**Situación:** el producto `premium` está creado y activo en Play Console (2,99 USD, opción `compra-unica`). La `1.0.0` está publicada y la `1.1.0`, en revisión; las dos siguen con «todo gratis» (D-040).

**Qué dice Google** (consultado el 2026-12-27 en la documentación de prueba de Play Billing y en las páginas de ayuda 6062777 y 2741495):
- Un **probador de licencias** puede comprar desde una app instalada a mano, **incluso firmada con la clave de depuración**. Tienen que coincidir el nombre del paquete y la cuenta.
- La app tiene que estar publicada en algún canal (lo está en producción) y el producto, activo.
- Si la app no vino de Play, la compra se hace con la **primera cuenta del teléfono**: tiene que estar en la lista de probadores de licencias.
- Medios de pago de prueba: «siempre aprueba», «siempre rechaza» y las tarjetas lentas, que aprueban o rechazan a los pocos minutos. Si la app no confirma la compra en 3 minutos, Google la reembolsa sola.
- Para volver a comprar con la misma cuenta, se reembolsa y revoca el pedido en Play Console → Gestión de pedidos. Un reembolso no se puede deshacer.

**El interruptor `PREMIUM_PLAY_TEST`** (solo en depuración, como `PREMIUM_DEBUG`):
- apaga «todo gratis» y usa la tienda real de Google Play;
- lee el perfil como **no fundador** (`AccessPolicy.foundersIgnored`), para poder comprar en el moto g55, que ya era fundador. Al guardar deja «sin decidir», que en la versión normal vuelve a ser fundador, así que el moto no pierde nada;
- en el release no se compila (`kDebugMode`): lo vigila un test de arquitectura.

```powershell
flutter build apk --debug --dart-define=PREMIUM_PLAY_TEST=true
adb install -r build\app\outputs\flutter-apk\app-debug.apk   # conserva el progreso
```

**Plan de prueba en el moto g55** (Zona de Padres → Premium):

| # | Paso | Se espera |
|---|---|---|
| P1 | Abrir «Premium» | Precio de Google Play (2,99 USD o su equivalente local), botón «Comprar» y «Restaurar compra»; sin Premium, las rondas de oro en adelante se juegan como plata (D-043) |
| P2 | Comprar con «siempre rechaza» | Vuelve sin Premium y sin mensaje de error duro |
| P3 | Comprar con «siempre aprueba» | «Activo»; se abren las rondas y «Jugar sin tiempo»; no llega el correo de cancelación a los 3 minutos (la compra se confirmó) |
| P4 | Cerrar y abrir la app | Sigue activo |
| P5 | «Restaurar compra» | Sigue activo, sin volver a cobrar |
| P6 | Reembolsar y revocar el pedido en Play Console; volver a abrir la app | Pierde Premium y los ajustes Premium vuelven a los gratis |
| P7 | Comprar con la tarjeta lenta que aprueba | «Pago pendiente» y, a los minutos, «Activo» |
| P8 | Reembolsar y revocar; volver a instalar la versión normal (`--release`, sin interruptor) | Vuelve a ser fundador, con todo su progreso |

