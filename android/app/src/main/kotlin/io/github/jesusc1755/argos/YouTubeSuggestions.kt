package io.github.jesusc1755.argos

import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder

/**
 * Sugerencias de búsqueda mientras se escribe. Es el servicio público de autocompletado con el
 * filtro de YouTube (`ds=yt`); devuelve JSON simple: `["texto", ["sugerencia", …], …]`.
 */
object YouTubeSuggestions {
    private const val URL = "https://suggestqueries.google.com/complete/search"

    /** JSON crudo con las sugerencias para [query]; lo interpreta Dart. */
    fun fetch(query: String): String {
        val encoded = URLEncoder.encode(query, "UTF-8")
        val connection = URL("$URL?client=firefox&ds=yt&hl=es&q=$encoded").openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 5_000
            connection.readTimeout = 5_000
            val code = connection.responseCode
            if (code != HttpURLConnection.HTTP_OK) throw IOException("HTTP $code de las sugerencias")
            return connection.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
        } finally {
            connection.disconnect()
        }
    }
}
