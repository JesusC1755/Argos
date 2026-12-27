package io.github.jesusc1755.argos

import android.content.Context
import java.io.File
import java.io.IOException
import java.security.MessageDigest
import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.CompletableDeferred

/**
 * Análisis de un enlace de YouTube con caché para la reproducción y la descarga.
 * Las URLs de los streams caducan a las ~6 h; 3 h deja margen.
 */
object YouTubeAnalysis {
    data class Analysis(val json: String, val fromCache: Boolean)

    private const val TTL_MS = 3L * 60 * 60 * 1000
    private val pendingByVideo = ConcurrentHashMap<String, CompletableDeferred<Analysis>>()

    private fun dir(context: Context) = File(context.cacheDir, "info")

    private fun fileFor(context: Context, url: String): File {
        val hash = MessageDigest.getInstance("SHA-256").digest(url.toByteArray())
            .joinToString("") { "%02x".format(it) }
            .take(32)
        return File(dir(context), "$hash.json")
    }

    /** Reutiliza la caché; si falta, comparte una consulta por ID entre los consumidores. */
    suspend fun cachedOrAnalyze(context: Context, url: String): Analysis {
        val videoId = YouTubeExtractor.videoIdOf(url) ?: throw IOException("El enlace no es de un video de YouTube")
        val canonicalUrl = canonicalUrl(videoId)
        cached(context, url, canonicalUrl)?.let { return Analysis(it, fromCache = true) }

        val pending = CompletableDeferred<Analysis>()
        pendingByVideo.putIfAbsent(videoId, pending)?.let { return it.await() }

        val result = runCatching {
            // Otro consumidor pudo escribir la caché antes de que se registrara esta consulta.
            val cached = cached(context, url, canonicalUrl)
            if (cached != null) {
                Analysis(cached, fromCache = true)
            } else {
                val json = YouTubeExtractor.analyze(videoId)
                save(context, canonicalUrl, json)
                Analysis(json, fromCache = false)
            }
        }
        pendingByVideo.remove(videoId, pending)
        result.fold(pending::complete, pending::completeExceptionally)
        return result.getOrThrow()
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

    private fun canonicalUrl(videoId: String) = "https://www.youtube.com/watch?v=$videoId"

    /** Análisis vigente para el video. Acepta las entradas guardadas con el enlace original. */
    fun cached(context: Context, url: String): String? {
        val videoId = YouTubeExtractor.videoIdOf(url) ?: return null
        return cached(context, url, canonicalUrl(videoId))
    }

    private fun cached(context: Context, url: String, canonicalUrl: String): String? =
        readCache(fileFor(context, canonicalUrl))
            ?: url.takeIf { it != canonicalUrl }?.let { readCache(fileFor(context, it)) }

    private fun readCache(file: File): String? {
        if (!file.isFile || System.currentTimeMillis() - file.lastModified() >= TTL_MS) return null
        return try {
            file.readText()
        } catch (_: Exception) {
            null
        }
    }

    fun discard(context: Context, url: String) {
        fileFor(context, url).delete()
        val videoId = YouTubeExtractor.videoIdOf(url) ?: return
        val canonicalUrl = canonicalUrl(videoId)
        if (url != canonicalUrl) fileFor(context, canonicalUrl).delete()
    }

    fun cleanExpired(context: Context) {
        val now = System.currentTimeMillis()
        dir(context).listFiles()?.forEach { if (now - it.lastModified() >= TTL_MS) it.delete() }
    }
}
