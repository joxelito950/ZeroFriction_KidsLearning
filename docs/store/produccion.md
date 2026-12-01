# Solicitud de acceso a producción (HU-014, entrega 5)

Preparada el 2026-11-30 para pedir el acceso a producción en cuanto la prueba cerrada cumpla **14 días seguidos con al menos 12 testers** (hacia el 2026-12-02). Las respuestas se basan en lo que pasó de verdad en la prueba (versiones `1.0.0-rc.5` a `1.0.0-rc.8`, tabla de versiones en [README.md](README.md)). Respuestas del dueño el 2026-11-30: unos 25 testers, ningún comentario más que los de la sección 2, y el botón «Solicitar acceso a producción» ya está activo.

## 1. Antes de pedirlo

| # | Comprobación | Dónde |
|---|---|---|
| 1 | La prueba cerrada lleva **14 días seguidos** con **12 o más testers inscritos** (si bajan de 12, el contador vuelve a cero) | Play Console → Prueba → Prueba cerrada → Testers |
| 2 | El botón **«Solicitar acceso a producción»** está activo | Play Console → Panel |
| 3 | Formularios de **Contenido de la app** completos: privacidad, anuncios (no), acceso a la app, clasificación de contenido, público objetivo (5 años o menos y 6–8), Seguridad de los datos (no se recogen) | Play Console → Política → Contenido de la app; respuestas en HU-014 sección 5 |
| 4 | La política de privacidad publicada coincide con la de la app | `https://joxelito950.github.io/ZeroFriction_KidsLearning/privacy/` |
| 5 | La ficha tiene icono de 512 px, gráfico destacado y al menos 2 capturas | [ficha.md](ficha.md), `capturas/` |

## 2. Respuestas (el formulario las pide en el idioma de Play Console)

### Sobre la prueba cerrada

**¿Qué tan fácil fue reclutar testers?** **Fácil** (propuesta: se reunieron unos 25, el doble del mínimo; el dueño puede elegir otra opción)

**Describe la participación de los testers durante la prueba cerrada.**

> Unos 25 testers, el doble de los 12 que pide la prueba, entre familia, amigos y familias con niños pequeños. Cada tester instaló la app en el teléfono o la tablet de casa y la usó con sus hijos de 2 a 5 años. Durante la prueba publicamos cuatro versiones (rc.5 a rc.8, del 18 al 27 de noviembre): cada una añadía juegos o arreglos, y los testers la recibían como actualización sin perder el progreso del niño. La app tiene un botón «Enviar comentarios» en la Zona de Padres que abre un correo preparado con el modelo del teléfono y la versión, y también recibimos comentarios directos de los padres.

**Resume los comentarios que recibiste y cómo los recogiste.**

> Los comentarios llegaron por el correo de «Enviar comentarios» y en conversaciones con los padres. Los principales:
> - En «Su progreso», los padres confundían la ronda que juega el niño con las medallas ganadas, y al elegir una ronda más fácil creían que el niño perdía lo conseguido.
> - En «Clasificar», un padre no veía que la tarjeta con la muestra era una cesta: parecía un objeto más.
> - Algunos padres probaron solo en tablets; no hubo fallos de diseño.

### Sobre la app

**¿Quién es el público objetivo?**

> Niños y niñas de 2 a 5 años, acompañados por sus padres. Los padres configuran la app desde una Zona de Padres protegida con una multiplicación (tiempo de juego, hora de dormir, idioma, dificultad).

**Describe el valor que la app aporta a los usuarios.**

> ToddlerLogic tiene juegos de lógica y atención sin anuncios, sin compras y sin recoger datos: memoria, sombras, encontrar el diferente, llevar cada vehículo a su sitio, clasificar por color y tamaño, opuestos y contar cantidades. Los niveles crecen poco a poco en ocho rondas con medallas, sin textos para el niño, y la app funciona sin conexión. Para los padres hay un límite de tiempo diario, hora de dormir, un resumen del progreso y 24 actividades sin pantallas con materiales de casa. Está en 9 idiomas.

**¿Cuántas instalaciones esperas en el primer año?** **0–10.000** (confirmado por el dueño el 2026-11-30: expectativas bajas el primer año)

### Preparación para producción

**¿Qué cambios hiciste a partir de la prueba cerrada?**

> - «Su progreso» separa la ronda que se juega de las medallas ganadas, y los botones de ronda ya no llevan medalla: cambiar de ronda no quita nada (HU-034).
> - La cesta de «Clasificar» es ahora una cesta de mimbre ilustrada en la que los objetos caen dentro (HU-027).
> - En horizontal, las piezas de «Clasificar» y de «Sombras» se salían de su bandeja en algunos teléfonos; arreglado y vigilado con tests en miles de tamaños de pantalla.
> - Más juegos y ajustes de cada versión, siempre conservando el progreso del niño al actualizar.

**¿Cómo decidiste que la app está lista para producción?**

> Cada versión pasó más de 2.500 tests automáticos (lógica, pantallas en 4 tamaños de teléfono, en vertical y horizontal, en 9 idiomas y con el texto ampliado), una prueba en un teléfono real (moto g55) y en un emulador de Android 8 de gama baja. Las últimas versiones no recibieron informes de fallos de los testers, la app no pide permisos, no usa internet y no recoge datos.

## 3. Después de pedirlo

**Solicitud enviada el 2026-11-30 a las 2:27 p. m.** Play Console: «Estamos revisando el formulario de solicitud. Le enviaremos al propietario de la cuenta un correo electrónico con una actualización. Este proceso suele demorar 7 días o menos».


1. Google revisa la solicitud (suele tardar hasta 7 días).
2. Mientras tanto, la prueba cerrada sigue: conviene subir la `1.0.0-rc.9` (Opuestos, ¿Cuántos hay?, actividades en 9 idiomas) para que los testers la usen antes de producción.
3. Con el acceso aprobado, se publica la **`1.0.0`** en producción (HU-014 R1) con el mismo contenido que la última rc probada, y se anota aquí y en la tabla de versiones.
