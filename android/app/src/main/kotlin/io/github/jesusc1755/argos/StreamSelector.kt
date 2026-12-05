package io.github.jesusc1755.argos

import org.json.JSONObject
import java.io.IOException

/**
 * Elige qué pistas del análisis (`YouTubeExtractor`) se usan, igual para descargar y para
 * reproducir: el audio AAC original de mayor bitrate y el video H.264 de la calidad pedida.
 */
object StreamSelector {
    /** Una pista elegida; [size] es 0 si YouTube no informa su tamaño. */
    class Track(val url: String, val size: Long)

    class Selection(val video: Track?, val audio: Track)

    private const val DEFAULT_HEIGHT = 1080

    fun formatsOf(analysisJson: String): List<JSONObject> =
        JSONObject(analysisJson).getJSONArray("formats").let { list -> (0 until list.length()).map { list.getJSONObject(it) } }

    /** [height] <= 0 elige la mayor calidad (1080p). Sin [withVideo] solo se elige el audio. */
    fun select(formats: List<JSONObject>, height: Int, withVideo: Boolean): Selection {
        val audio = formats
            .filter { it.optString("vcodec") == "none" && it.optString("acodec").startsWith("mp4a") }
            .sortedWith(
                compareByDescending<JSONObject> { it.optBoolean("audio_is_default", true) }
                    .thenByDescending { it.optDouble("tbr", 0.0) }
            )
            .firstOrNull() ?: throw IOException("Sin pista de audio AAC")
        return Selection(if (withVideo) pickVideo(formats, height) else null, trackOf(audio))
    }

    private fun pickVideo(formats: List<JSONObject>, height: Int): Track {
        val videos = formats.filter { it.optString("vcodec").startsWith("avc1") && it.optString("acodec") == "none" }
        val target = if (height > 0) height else DEFAULT_HEIGHT
        val video = videos.filter { resolutionOf(it) <= target }
            .maxWithOrNull(compareBy<JSONObject>({ resolutionOf(it) }, { it.optDouble("tbr", 0.0) }))
            ?: videos.minByOrNull { resolutionOf(it) }
            ?: throw IOException("Sin pista de vídeo H.264")
        return trackOf(video)
    }

    /** Resolución "estándar" = lado menor (1080 en 1920x1080 y en 1080x1920), como en Dart. */
    private fun resolutionOf(f: JSONObject) = minOf(f.optInt("width"), f.optInt("height"))

    private fun trackOf(f: JSONObject) = Track(f.getString("url"), f.optLong("filesize"))
}
