package io.github.jesusc1755.argos

/**
 * Versiones de los clientes de YouTube que imita Argos: la ÚNICA fuente de estas constantes.
 *
 * Si YouTube rechaza un cliente, se actualizan aquí con las de yt-dlp
 * (`yt_dlp/extractor/youtube/_base.py`, entradas `web`, `ios` e `ios_producer`), o con
 * `dart run tool/update_clients.dart`, que lo hace y lo comprueba contra YouTube.
 *
 * Formato rígido, porque `tool/` lee y reescribe este archivo: dentro de cada `object` de cliente,
 * una constante por línea con la forma `const val NOMBRE = "valor"`. Los nombres que la
 * herramienta conoce son `ID`, `VERSION`, `DEVICE_MODEL` y `OS_VERSION`. No cambiar la forma de
 * esas líneas ni mover las constantes fuera de su `object`.
 */
object YouTubeClients {
    /** Cliente WEB: búsqueda, canales, descripción, comentarios y relacionados. */
    object Web {
        const val NAME = "WEB"
        const val ID = "1"
        const val VERSION = "2.20251201.01.00"
        const val USER_AGENT =
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
    }

    /** Cliente IOS_PRODUCER: el análisis de un video (formatos con URL directa) y su reproducción. */
    object IosProducer {
        const val NAME = "IOS_PRODUCER"
        const val ID = "92"
        const val VERSION = "0.147.945"
        const val DEVICE_MODEL = "iPhone16,2"
        const val OS_VERSION = "18.3.2.22D82"
        val USER_AGENT = iosUserAgent("com.google.ios.youtubeproducer", VERSION, DEVICE_MODEL, OS_VERSION)
    }

    /** Cliente IOS: la lista de subtítulos (IOS_PRODUCER no la trae). */
    object Ios {
        const val NAME = "IOS"
        const val ID = "5"
        const val VERSION = "20.10.4"
        const val DEVICE_MODEL = "iPhone16,2"
        const val OS_VERSION = "18.3.2.22D82"
        val USER_AGENT = iosUserAgent("com.google.ios.youtube", VERSION, DEVICE_MODEL, OS_VERSION)
    }

    /** `com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)`. */
    private fun iosUserAgent(app: String, version: String, deviceModel: String, osVersion: String): String {
        val os = osVersion.split('.').take(3).joinToString("_")
        return "$app/$version ($deviceModel; U; CPU iOS $os like Mac OS X;)"
    }
}
