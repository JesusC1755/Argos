package io.github.jesusc1755.argos.update

import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/**
 * Consulta los releases de Argos en GitHub, sin cuenta ni claves (el repositorio es público).
 * Solo hace la petición: `ReleaseParser` (Dart) interpreta el JSON.
 */
object GitHubReleases {
    private const val REPO = "JesusC1755/Argos"
    private const val LATEST_URL = "https://api.github.com/repos/$REPO/releases/latest"

    /** JSON crudo del último release publicado. */
    fun latest(): String = get(LATEST_URL, notFound = "Aún no hay versiones publicadas de Argos")

    /** Texto de un archivo pequeño de un release (las sumas SHA-256). */
    fun fetchText(url: String): String = get(url)

    private fun get(url: String, notFound: String? = null): String {
        val connection = URL(url).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 10_000
            connection.readTimeout = 15_000
            connection.setRequestProperty("Accept", "application/vnd.github+json")
            connection.setRequestProperty("User-Agent", "Argos")
            val code = connection.responseCode
            if (code == HttpURLConnection.HTTP_NOT_FOUND && notFound != null) throw IOException(notFound)
            if (code != HttpURLConnection.HTTP_OK) throw IOException("HTTP $code de GitHub")
            return connection.inputStream.bufferedReader().use { it.readText() }
        } finally {
            connection.disconnect()
        }
    }
}
