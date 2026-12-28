package io.github.jesusc1755.argos.update

import java.io.IOException
import java.net.URL
import javax.net.ssl.HttpsURLConnection

/**
 * Consulta los releases de Argos en GitHub, sin cuenta ni claves (el repositorio es público).
 * Solo hace la petición: `ReleaseParser` (Dart) interpreta el JSON.
 */
object GitHubReleases {
    private const val REPO = "JesusC1755/Argos"
    private val versionTag = Regex("""v?[0-9]+\.[0-9]+\.[0-9]+""")

    /** Página de publicaciones. Dart selecciona la versión estable más alta. */
    fun page(number: Int, size: Int): String {
        require(number > 0 && size in 1..100)
        return get("https://api.github.com/repos/$REPO/releases?per_page=$size&page=$number", api = true)
    }

    fun checksums(tag: String): String = get(assetUrl(tag, "SHA256SUMS.txt"))

    fun assetUrl(tag: String, name: String): String {
        require(versionTag.matches(tag)) { "La etiqueta de la actualización no es válida." }
        return "https://github.com/$REPO/releases/download/$tag/$name"
    }

    private fun get(url: String, api: Boolean = false): String {
        val connection = URL(url).openConnection() as HttpsURLConnection
        try {
            connection.connectTimeout = 10_000
            connection.readTimeout = 15_000
            if (api) connection.setRequestProperty("Accept", "application/vnd.github+json")
            connection.setRequestProperty("User-Agent", "Argos")
            val code = connection.responseCode
            if (code != HttpsURLConnection.HTTP_OK) throw IOException("GitHub no respondió correctamente (HTTP $code).")
            return connection.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
        } finally {
            connection.disconnect()
        }
    }
}
