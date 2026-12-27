package io.github.jesusc1755.argos

import org.json.JSONArray
import org.json.JSONObject
import org.schabi.newpipe.extractor.MediaFormat
import org.schabi.newpipe.extractor.NewPipe
import org.schabi.newpipe.extractor.ServiceList
import org.schabi.newpipe.extractor.downloader.Downloader
import org.schabi.newpipe.extractor.downloader.Request
import org.schabi.newpipe.extractor.downloader.Response
import org.schabi.newpipe.extractor.exceptions.ReCaptchaException
import org.schabi.newpipe.extractor.exceptions.SignInConfirmNotBotException
import org.schabi.newpipe.extractor.stream.AudioTrackType
import org.schabi.newpipe.extractor.stream.DeliveryMethod
import org.schabi.newpipe.extractor.stream.Stream
import org.schabi.newpipe.extractor.stream.StreamType
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/** Adapta las pistas directas de NewPipe al análisis que comparten Flutter y Media3. */
object YouTubeExtractor {
    class VerificationRequired : IOException("YouTube pidió verificar esta reproducción.")

    /** Identificador HTTP que usan el reproductor y la descarga al leer las pistas. */
    val USER_AGENT = YouTubeClients.IosProducer.USER_AGENT

    private val idPatterns = listOf(
        Regex("""^https?://(?:www\.|m\.|music\.)?youtube\.com/(?:watch\?(?:.*&)?v=|shorts/|live/|embed/|v/)([A-Za-z0-9_-]{11})"""),
        Regex("""^https?://(?:www\.)?youtu\.be/([A-Za-z0-9_-]{11})"""),
        Regex("""^https?://(?:www\.)?youtube-nocookie\.com/embed/([A-Za-z0-9_-]{11})"""),
    )

    /** Id del vídeo si [url] es de YouTube; null para cualquier otro sitio. */
    fun videoIdOf(url: String): String? =
        idPatterns.firstNotNullOfOrNull { it.find(url.trim())?.groupValues?.get(1) }

    private val service by lazy {
        NewPipe.init(NewPipeHttp())
        ServiceList.YouTube
    }

    fun analyze(videoId: String): String {
        val url = "https://www.youtube.com/watch?v=$videoId"
        try {
            val extractor = service.getStreamExtractor(url)
            extractor.fetchPage()
            if (extractor.id != videoId) throw IOException("La respuesta es de otro video")
            if (extractor.streamType != StreamType.VIDEO_STREAM) {
                throw IOException("Este video requiere un formato de reproducción distinto")
            }

            val videos = extractor.videoOnlyStreams.mapNotNull { stream ->
                val codec = stream.codec?.takeIf { it.startsWith("avc1") } ?: return@mapNotNull null
                if (stream.format != MediaFormat.MPEG_4 || stream.width <= 0 || stream.height <= 0) {
                    return@mapNotNull null
                }
                directFormat(stream, "mp4", codec, "none")
                    ?.put("width", stream.width)
                    ?.put("height", stream.height)
                    ?.put("fps", stream.fps.takeIf { it > 0 })
                    ?.put("format_note", "${minOf(stream.width, stream.height)}p")
            }
            val audio = extractor.audioStreams.mapNotNull { stream ->
                val codec = stream.codec?.takeIf { it.startsWith("mp4a") } ?: return@mapNotNull null
                if (stream.format != MediaFormat.M4A) return@mapNotNull null
                directFormat(stream, "m4a", "none", codec)?.apply {
                    put("audio_is_default", stream.audioTrackType == null || stream.audioTrackType == AudioTrackType.ORIGINAL)
                    stream.itagItem?.sampleRate?.takeIf { it > 0 }?.let { put("asr", it) }
                    stream.itagItem?.audioChannels?.takeIf { it > 0 }?.let { put("audio_channels", it) }
                }
            }
            if (videos.isEmpty() || audio.isEmpty()) {
                throw IOException("NewPipe no devolvió pistas directas H.264 y AAC para este video")
            }

            return JSONObject()
                .put("id", videoId)
                .put("webpage_url", url)
                .put("title", extractor.name)
                .put("uploader", extractor.uploaderName)
                .put("duration", extractor.length)
                .put("thumbnail", extractor.thumbnails.maxByOrNull { it.width }?.url)
                .put("formats", JSONArray(videos + audio))
                .toString()
        } catch (_: SignInConfirmNotBotException) {
            throw VerificationRequired()
        } catch (_: ReCaptchaException) {
            throw VerificationRequired()
        }
    }

    private fun directFormat(stream: Stream, extension: String, videoCodec: String, audioCodec: String): JSONObject? {
        if (!stream.isUrl || stream.deliveryMethod != DeliveryMethod.PROGRESSIVE_HTTP ||
            !stream.content.startsWith("https://")
        ) return null
        return JSONObject()
            .put("format_id", stream.id)
            .put("url", stream.content)
            .put("ext", extension)
            .put("protocol", "https")
            .put("vcodec", videoCodec)
            .put("acodec", audioCodec)
            .apply {
                val itag = stream.itagItem
                itag?.contentLength?.takeIf { it > 0 }?.let { put("filesize", it) }
                itag?.bitrate?.takeIf { it > 0 }?.let { put("tbr", it / 1000.0) }
            }
    }

    private class NewPipeHttp : Downloader() {
        override fun execute(request: Request): Response {
            val connection = URL(request.url()).openConnection() as HttpURLConnection
            try {
                connection.requestMethod = request.httpMethod()
                connection.connectTimeout = 8_000
                connection.readTimeout = 10_000
                request.headers().forEach { (name, values) ->
                    values.forEach { connection.addRequestProperty(name, it) }
                }
                request.dataToSend()?.let { body ->
                    connection.doOutput = true
                    connection.setFixedLengthStreamingMode(body.size)
                    connection.outputStream.use { it.write(body) }
                }

                val status = connection.responseCode
                if (status == HttpURLConnection.HTTP_UNAUTHORIZED) {
                    throw IOException("YouTube requiere iniciar sesión para abrir este video")
                }
                val stream = if (status >= 400) connection.errorStream else connection.inputStream
                val body = stream?.bufferedReader()?.use { it.readText() }
                val headers = connection.headerFields.entries
                    .mapNotNull { (name, values) -> name?.let { it to values } }
                    .toMap()
                return Response(status, connection.responseMessage, headers, body, connection.url.toString())
            } finally {
                connection.disconnect()
            }
        }
    }
}
