package io.github.jesusc1755.argos

import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/**
 * Subtítulos de un video. La lista de pistas sale de una petición `player` con el cliente IOS
 * (`IOS_PRODUCER`, el que usa el análisis, no las trae) y cada pista se descarga en VTT desde su
 * propia URL, que firma YouTube.
 *
 * Si YouTube deja de devolver pistas, actualizar las constantes con las de yt-dlp
 * (`yt_dlp/extractor/youtube/_base.py`, entrada `ios`).
 */
object YouTubeSubtitles {
    private const val CLIENT_NAME = "IOS"
    private const val CLIENT_ID = "5"
    private const val CLIENT_VERSION = "20.10.4"
    private const val DEVICE_MODEL = "iPhone16,2"
    private const val OS_VERSION = "18.3.2.22D82"
    private const val USER_AGENT =
        "com.google.ios.youtube/$CLIENT_VERSION ($DEVICE_MODEL; U; CPU iOS 18_3_2 like Mac OS X;)"

    /** Solo se descargan subtítulos de aquí: la URL llega de Dart y no debe llevar a otro sitio. */
    private const val TIMED_TEXT_URL = "https://www.youtube.com/api/timedtext?"

    /** Las pistas de [videoId] como JSON (`captionTracks` de YouTube); `{}` si el video no tiene subtítulos. */
    fun tracks(videoId: String): String {
        val response = YouTubeApi.post("player", requestBody(videoId), CLIENT_ID, CLIENT_VERSION, USER_AGENT)
        val tracklist = response.optJSONObject("captions")?.optJSONObject("playerCaptionsTracklistRenderer")
        return (tracklist ?: JSONObject()).toString()
    }

    /** El texto VTT de la pista que está en [url]. */
    fun vtt(url: String): String {
        if (!url.startsWith(TIMED_TEXT_URL)) throw IOException("Dirección de subtítulos no válida")
        val withFormat = if ("fmt=" in url) url else "$url&fmt=vtt"
        val connection = URL(withFormat).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 10_000
            connection.readTimeout = 15_000
            connection.setRequestProperty("User-Agent", USER_AGENT)
            val code = connection.responseCode
            if (code != HttpURLConnection.HTTP_OK) throw IOException("HTTP $code de los subtítulos")
            return connection.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
        } finally {
            connection.disconnect()
        }
    }

    private fun requestBody(videoId: String): JSONObject = JSONObject()
        .put(
            "context", JSONObject().put(
                "client", JSONObject()
                    .put("clientName", CLIENT_NAME)
                    .put("clientVersion", CLIENT_VERSION)
                    .put("deviceMake", "Apple")
                    .put("deviceModel", DEVICE_MODEL)
                    .put("userAgent", USER_AGENT)
                    .put("osName", "iPhone")
                    .put("osVersion", OS_VERSION)
                    .put("hl", "es")
                    .put("gl", "CO")
            )
        )
        .put("videoId", videoId)
        .put("contentCheckOk", true)
        .put("racyCheckOk", true)
}
