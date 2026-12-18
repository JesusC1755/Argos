package io.github.jesusc1755.argos

import android.content.Context
import java.io.File
import java.io.IOException
import java.security.MessageDigest

/**
 * Análisis de un enlace de YouTube con caché para la reproducción y la descarga.
 * Las URLs de los streams caducan a las ~6 h; 3 h deja margen.
 */
object YouTubeAnalysis {
    private const val TTL_MS = 3L * 60 * 60 * 1000

    private fun dir(context: Context) = File(context.cacheDir, "info")

    private fun fileFor(context: Context, url: String): File {
        val hash = MessageDigest.getInstance("SHA-256").digest(url.toByteArray())
            .joinToString("") { "%02x".format(it) }
            .take(32)
        return File(dir(context), "$hash.json")
    }

    /** Reutiliza un análisis vigente antes de consultar a YouTube. */
    fun cachedOrAnalyze(context: Context, url: String): String =
        cached(context, url) ?: analyze(context, url)

    /** Consulta a YouTube, guarda el resultado en la caché y lo devuelve. */
    fun analyze(context: Context, url: String): String {
        val videoId = YouTubeExtractor.videoIdOf(url) ?: throw IOException("El enlace no es de un video de YouTube")
        return YouTubeExtractor.analyze(videoId).also { save(context, url, it) }
    }

    private fun save(context: Context, url: String, json: String) {
        try {
            val target = fileFor(context, url)
            target.parentFile?.mkdirs()
            val tmp = File(target.parentFile, target.name + ".tmp")
            tmp.writeText(json)
            if (!tmp.renameTo(target)) tmp.delete()
        } catch (_: Exception) {
            // Sin caché la descarga simplemente vuelve a consultar a YouTube.
        }
    }

    /** Análisis vigente para [url], o null si no existe o caducó. */
    fun cached(context: Context, url: String): String? {
        val file = fileFor(context, url)
        if (!file.isFile || System.currentTimeMillis() - file.lastModified() >= TTL_MS) return null
        return try {
            file.readText()
        } catch (_: Exception) {
            null
        }
    }

    fun discard(context: Context, url: String) {
        fileFor(context, url).delete()
    }

    fun cleanExpired(context: Context) {
        val now = System.currentTimeMillis()
        dir(context).listFiles()?.forEach { if (now - it.lastModified() >= TTL_MS) it.delete() }
    }
}
