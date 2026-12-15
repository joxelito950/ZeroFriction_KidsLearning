# Borradores para la versión con pago (HU-006, entrega 3)

**Estado: borrador. No publicar todavía.** Mientras todo sea gratis (D-040), la política publicada ([privacy/es.md](../privacy/es.md), [privacy/en.md](../privacy/en.md)), la ficha ([ficha.md](ficha.md)) y el formulario de Play Console siguen diciendo la verdad de las versiones gratis: sin internet y sin compras. Estos textos se copian a su sitio **en la misma rama que apague «todo gratis»**, antes de subir esa versión.

Por qué cambian: la biblioteca de Google Play Billing añade `BILLING`, `INTERNET` y `ACCESS_NETWORK_STATE` ([HU-006 §15.2](../hu/HU-006-pago-unico.md)). La app sigue sin servidores propios ni analítica: solo habla con la app de Google Play del teléfono para el precio, la compra y «Restaurar compra».

## 1. Política de privacidad

> **2026-12-15:** la `1.0.0` ya publica una versión intermedia de la política (en los 9 idiomas): explica los tres permisos, que la app aún no los usa y quiénes son los fundadores. Al publicar el pago, partir de esa versión y aplicar los cambios de abajo (resumen, compras), traducidos a los 9 idiomas.

Fecha nueva en «Última actualización». Cambios sección por sección (lo que no aparece queda igual).

### Español

**Introducción** (sustituye «y sin conexión a internet»):

> ToddlerLogic es una app de juegos para niños pequeños. Está pensada para que la use un niño acompañado de un adulto, sin cuentas y sin anuncios.

**Resumen:**

> - ToddlerLogic **no recoge, no envía y no comparte ningún dato**, ni del niño ni del adulto.
> - La app solo se conecta a Google Play, y solo para el pago único de Premium: mostrar el precio, comprar y restaurar la compra. Los juegos funcionan sin internet.
> - No hay anuncios, analítica, registro de errores remoto ni otros servicios de terceros.
> - Lo poco que la app recuerda se guarda solo en este teléfono.

**Qué se guarda en el teléfono** (sustituye la línea de Premium):

> - Si Premium está desbloqueado en este teléfono, y si se desbloqueó con la compra o por haber usado la app antes de que existiera el pago.

**Permisos:**

> La app no pide ningún permiso al usuario: no accede a la cámara, el micrófono, la ubicación, los contactos ni los archivos. Para el pago incluye tres permisos que Android concede sin preguntar: el de facturación de Google Play, el de acceso a internet y el de consultar si hay conexión. Solo los usa la biblioteca de pagos de Google Play.

**Compras** (sustituye la sección):

> La app se puede usar gratis. Premium es un **pago único**, sin suscripción, que desbloquea más rondas y ajustes. El botón de compra está en la Zona de Padres, protegida por un desafío para adultos; los niños no ven ofertas ni botones de compra mientras juegan.
>
> El pago lo hace Google Play: la app nunca ve ni guarda datos de pago, tarjetas ni la cuenta de Google. Google Play solo le dice a la app si Premium está comprado, y la app guarda ese dato en el teléfono. Para saber qué datos trata Google en el pago, consulta la [política de privacidad de Google](https://policies.google.com/privacy).
>
> Quien usaba la app antes de que existiera el pago conserva Premium en ese teléfono sin pagar. Si borra los datos de la app, la desinstala o cambia de teléfono, lo pierde, porque la app no hace copias de seguridad.

### English

**Introduction:**

> ToddlerLogic is a games app for young children. It is designed for a child playing with an adult, with no accounts and no ads.

**Summary:**

> - ToddlerLogic **does not collect, send or share any data**, from the child or the adult.
> - The app only connects to Google Play, and only for the one-time Premium payment: to show the price, to buy and to restore the purchase. The games work offline.
> - There are no ads, analytics, remote crash reporting or other third-party services.
> - The little the app remembers is stored only on this phone.

**What is stored on the phone** (replaces the Premium line):

> - Whether Premium is unlocked on this phone, and whether it was unlocked by the purchase or by using the app before the payment existed.

**Permissions:**

> The app asks the user for no permissions: it does not access the camera, microphone, location, contacts or files. For the payment it includes three permissions that Android grants without asking: Google Play billing, internet access and checking whether there is a connection. Only the Google Play payments library uses them.

**Purchases:**

> The app can be used for free. Premium is a **one-time payment**, not a subscription, that unlocks more rounds and settings. The buy button is in the Parents' Zone, protected by an adult challenge; children see no offers or buy buttons while they play.
>
> Google Play handles the payment: the app never sees or stores payment details, cards or the Google account. Google Play only tells the app whether Premium has been bought, and the app stores that on the phone. To learn what data Google processes for the payment, see [Google's privacy policy](https://policies.google.com/privacy).
>
> Anyone who used the app before the payment existed keeps Premium on that phone without paying. Clearing the app's data, uninstalling it or changing phones loses it, because the app makes no backups.

**`privacy/index.md`:** sin cambios (sigue siendo cierto que no recoge, envía ni comparte datos).

## 2. Ficha de Google Play

En la descripción completa, «Tranquilidad para la familia»:

| Ahora | Con pago |
|---|---|
| • Sin recoger datos: todo se queda en el teléfono y funciona sin internet. | • Sin recoger datos: todo se queda en el teléfono y los juegos funcionan sin internet. |
| • No data collection: everything stays on the phone and it works offline. | • No data collection: everything stays on the phone and the games work offline. |

Línea nueva al final de la misma lista:

> • Premium con un pago único, sin suscripción: más rondas y ajustes, desde la Zona de padres. Quien ya usaba la app lo conserva.
>
> • Premium with a one-time payment, no subscription: more rounds and settings, from the Parents' Zone. Existing users keep it.

Descripción breve (75 caracteres) sin cambios: «sin anuncios ni datos» sigue siendo verdad. Google Play añade sola la etiqueta «Compras en la app» cuando existe el producto.

**Nota para el revisor** (Acceso a la app), sustituye la de [ficha.md](ficha.md):

> All features are available without an account. The Parents' Zone is opened by tapping "Parents' Zone" twice on the main menu and answering a multiplication written in words (for example, "seven times three" → 21). Premium is a one-time in-app purchase (product `premium`), offered only inside the Parents' Zone, under "Premium"; children never see offers while playing. Users who used the app before payments existed keep Premium without paying. The app has no ads, requests no runtime permissions and connects only to Google Play for the purchase. "Send feedback" in the Parents' Zone only opens the phone's email app with a prepared, unsent email; the app itself sends nothing.

## 3. Formulario de Play Console

| Sección | Ahora | Con pago |
|---|---|---|
| Seguridad de los datos | No recoge ni comparte datos | **Propuesta: igual.** La app no envía nada a servidores propios; la compra la gestiona Google Play. **Confirmar con la ayuda del formulario al rellenarlo** si pide declarar «Historial de compras». Si lo pide: recogido, no compartido, no opcional, finalidad «Funcionalidad de la app», cifrado en tránsito (lo hace Google Play) |
| Clasificación de contenido (IARC) | Sin compras | **Contiene compras digitales: sí** (repetir el cuestionario) |
| Anuncios | No | No |
| Familias | Público 5 años o menos y 6–8 | Igual. Cumple con la compra detrás del desafío para adultos (Zona de Padres) y sin ofertas durante el juego |
| Precio de la app | Gratis | Gratis (el pago es el producto `premium`, no la app) |

## 4. Orden al publicar el pago

1. Apagar «todo gratis» (D-040) en `lib/domain/settings/access_policy.dart`.
2. Copiar la sección 1 a `docs/privacy/es.md` y `en.md` con la fecha del día, y la sección 2 a `ficha.md`.
3. Subir la versión. **Antes** de enviarla a revisión, actualizar el formulario de seguridad de los datos y el IARC (sección 3).
4. La política publicada en GitHub Pages cambia al hacer merge a `main`: que coincida con el día en que la versión llega a la tienda.
