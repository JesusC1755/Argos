package io.github.jesusc1755.argos

import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/** Petición POST al API interno de YouTube (`/youtubei/v1/<endpoint>`), común a análisis y búsqueda. */
object YouTubeApi {
    private const val BASE_URL = "https://www.youtube.com/youtubei/v1"

    /** [clientId] y [clientVersion] son los del cliente de YouTube que se imita (cabeceras `X-Youtube-Client-*`). */
    fun post(endpoint: String, body: JSONObject, clientId: String, clientVersion: String, userAgent: String): JSONObject {
        val connection = URL("$BASE_URL/$endpoint?prettyPrint=false").openConnection() as HttpURLConnection
        try {
            connection.requestMethod = "POST"
            connection.connectTimeout = 10_000
            connection.readTimeout = 15_000
            connection.doOutput = true
            connection.setRequestProperty("User-Agent", userAgent)
            connection.setRequestProperty("Content-Type", "application/json")
            connection.setRequestProperty("X-Youtube-Client-Name", clientId)
            connection.setRequestProperty("X-Youtube-Client-Version", clientVersion)
            connection.setRequestProperty("Origin", "https://www.youtube.com")
            connection.outputStream.use { it.write(body.toString().toByteArray()) }
            val code = connection.responseCode
            if (code != HttpURLConnection.HTTP_OK) throw IOException("HTTP $code del API de YouTube")
            return JSONObject(connection.inputStream.bufferedReader().use { it.readText() })
        } finally {
            connection.disconnect()
        }
    }
}
