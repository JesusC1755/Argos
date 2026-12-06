# Argos

Un cliente de YouTube para Android, sin anuncios y sin cuenta de Google. Busca videos, los reproduce hasta 1080p, sigue sonando con la pantalla apagada y deja descargar video o audio. Las suscripciones, el historial y los ajustes se guardan solo en el teléfono: no hay servidor ni registro.

> Argos no es la app oficial de YouTube ni tiene relación con Google. Es un proyecto personal para uso propio y entre amigos. Usarlo puede ir contra las condiciones de servicio de YouTube, y puede dejar de funcionar cuando YouTube cambie algo.

## Qué hace

- **Sin anuncios:** extrae los streams directamente, así que no hay anuncios que bloquear.
- **Búsqueda y canales:** sugerencias al escribir, resultados paginados con botón para borrar lo escrito, y si buscas a un artista o youtuber su tarjeta arriba con **Suscribirse** y **Ver canal**. Página de cada canal con sus videos.
- **Inicio personalizado:** una mezcla de tus suscripciones, videos parecidos a lo que ves y tus búsquedas recientes, con filtros por tema, por suscripciones y para seguir viendo. La personalización es local: no hay cuenta ni perfil en ningún servidor.
- **Suscripciones locales:** sigues canales sin cuenta. La pestaña Suscripciones muestra sus novedades, con una fila de canales (punto azul si hay videos nuevos) y filtros: hoy, no vistos y continuar viendo.
- **Importar suscripciones:** trae las de tu cuenta de Google desde el archivo CSV de Google Takeout, sin iniciar sesión nunca. Avisa de los canales que ya no existen en YouTube y deja quitarlos.
- **Historial con reanudación:** recuerda hasta dónde viste cada video y sigue desde ahí. Se puede pausar y borrar.
- **Reproductor:** H.264 hasta 1080p con audio AAC, selector de calidad que conserva la posición, controles sobre el video, pantalla completa horizontal, anterior y siguiente, y reproducción automática del siguiente (se puede apagar).
- **Debajo del video:** descripción completa con enlaces y marcas de tiempo tocables, comentarios con paginación y videos relacionados reordenados con tus suscripciones y tu historial, con filtros.
- **Subtítulos:** botón CC con los idiomas del video y, además, traducción automática de YouTube a otros idiomas. Recuerda el idioma elegido para el siguiente video.
- **Compartir:** el menú de Android con el enlace del video.
- **Segundo plano:** el audio sigue con la app cerrada a medias o la pantalla apagada, con notificación y controles. Al volver atrás desde un video queda un mini-reproductor.
- **Ventana flotante (PiP):** al salir de la app el video pasa a una ventana flotante, o solo suena el audio. Se elige en Ajustes.
- **Descargas:** video en MP4 o solo audio en M4A, MP3, Opus o FLAC, con el peso de cada opción antes de bajar. Carpetas separadas para video y audio, a elegir. El progreso, el final y los errores se ven en la notificación, no dentro de la app.
- **Se actualiza sola:** avisa de versiones nuevas y las instala desde la propia app.

## Instalar

1. Entra en [Releases](https://github.com/JesusC1755/Argos/releases) y descarga el último `Argos-<versión>-Android-arm64.apk`.
2. Ábrelo y permite instalar apps de origen desconocido cuando el sistema lo pida.
3. Abre Argos.

Requisitos: Android 7.0 o superior en un teléfono de 64 bits (arm64), que son casi todos desde 2017.

Para comprobar la descarga, compara su suma con la de `SHA256SUMS.txt` del mismo release:

```bash
sha256sum Argos-<versión>-Android-arm64.apk
```

### Actualizar

Argos busca versiones nuevas al abrirse (como mucho una vez al día) y muestra una barra con **Actualizar**. También puedes buscarlas a mano en **Ajustes → Actualizaciones**. El primer intento pide el permiso de instalar apps; actívalo y vuelve a pulsar *Actualizar*. Al terminar, Android cierra Argos: ábrelo de nuevo.

Tus suscripciones y tu historial se conservan al actualizar. Esto solo funciona entre versiones firmadas con la misma clave.

### En teléfonos con ahorro de batería agresivo (Honor, Xiaomi…)

Si la reproducción en segundo plano se corta, en **Ajustes → Permisos** permite que Argos funcione sin ahorro de batería. Si la ventana flotante no aparece, comprueba en los ajustes del sistema que "Imagen en imagen" esté permitida para Argos.

## Compilar desde el código

Necesitas [Flutter](https://docs.flutter.dev/get-started/install) (Dart 3.3 o superior), el SDK de Android con su NDK y CMake, y conexión a internet la primera vez: el codificador MP3 (LAME 3.100) se descarga durante la compilación, con su suma de comprobación.

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

El APK queda en `build/app/outputs/flutter-apk/app-release.apk`. Solo se compila para `arm64-v8a`.

### Firma

Para firmar con tu propia clave crea `android/key.properties` (está en `.gitignore`) con `storeFile`, `storePassword`, `keyAlias` y `keyPassword`. Sin ese archivo, la release se firma con la clave de depuración, solo para pruebas locales. **Guarda una copia de tu clave:** si la pierdes, nadie podrá actualizar encima de las versiones ya instaladas.

### Publicar una versión

1. Sube `version:` en `pubspec.yaml` (el número tras `+` siempre crece).
2. Compila el APK release y copia en una carpeta por versión: `Argos-<versión>-Android-arm64.apk` y un `SHA256SUMS.txt` (`sha256sum`).
3. Crea en GitHub un release con la etiqueta `v<versión>`, las notas en la descripción y esos dos archivos adjuntos.

El actualizador busca el archivo que termina en `-Android-arm64.apk` y, si existe, `SHA256SUMS.txt`.

## Cómo está hecho

Interfaz en Flutter y lo nativo en Kotlin, comunicados por canales de plataforma.

- **Extracción de YouTube sin yt-dlp:** una petición a `/youtubei/v1/player` con el cliente `IOS_PRODUCER` devuelve URLs directas H.264 + AAC. La búsqueda, los canales, la descripción, los comentarios y los relacionados usan el cliente WEB; los subtítulos, el cliente `IOS`. Las constantes de los clientes están en `YouTubeExtractor.kt`, `YouTubeWeb.kt` y `YouTubeSubtitles.kt`: si YouTube las rechaza, hay que actualizarlas. YouTube puede pedir «confirmar que no eres un bot» o limitar las peticiones (error 429): Argos no lo esquiva, y por eso al abrir un video solo pide lo imprescindible y deja los comentarios y los subtítulos para cuando ya suena.
- **Reproducción:** Media3/ExoPlayer, con video y audio por separado unidos al reproducir. Lee por bloques de 10 MB, porque YouTube limita mucho las lecturas con rango abierto. Un servicio de sesión multimedia mantiene el audio en segundo plano.
- **Descargas:** 4 conexiones en paralelo con bloques de 10 MB. El MP4 se une con `MediaMuxer` y el audio se convierte con `MediaCodec` (y LAME para MP3), sin FFmpeg.
- **Datos locales:** SQLite (suscripciones e historial) y `shared_preferences` (ajustes).

Organización de `lib/`, por capas:

| Carpeta | Contenido |
|---|---|
| `domain/` | Modelos puros y puertos (interfaces) |
| `infrastructure/` | Canales nativos, parsers del JSON de YouTube, del CSV de Takeout y de GitHub, almacenes SQLite |
| `presentation/` | Controladores (estado), pantallas, pestañas y widgets |
| `core/` | Tema, formato de textos, versiones y registro |

La carpeta `android/app/src/main/kotlin/` tiene el extractor, la descarga, el reproductor y el servicio, y el instalador de actualizaciones.

## Pruebas

```bash
flutter test
```

Cubren los parsers (búsqueda, canales, descripción, comentarios, subtítulos, el CSV de Takeout y releases) con JSON real de YouTube en `test/fixtures/`, los controladores con motores falsos, varios widgets y los almacenes SQLite. La reproducción, las descargas, la ventana flotante y la instalación de actualizaciones se prueban a mano en el teléfono.
