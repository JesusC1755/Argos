package io.github.jesusc1755.argos.playback

import android.content.Context
import android.util.Log
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.VideoSize
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.MediaSource
import androidx.media3.exoplayer.source.MergingMediaSource
import androidx.media3.exoplayer.source.ProgressiveMediaSource
import io.github.jesusc1755.argos.DownloadEvents
import io.github.jesusc1755.argos.StreamSelector
import io.github.jesusc1755.argos.YouTubeAnalysis
import io.github.jesusc1755.argos.YouTubeExtractor
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

private const val TAG = "Argos"

/**
 * Reproduce un video de YouTube sin anuncios: video H.264 y audio AAC por separado, que ExoPlayer
 * une al reproducir. Es independiente de la vista (ver [attach]) para poder moverlo a un servicio
 * en segundo plano más adelante. Usar siempre desde el hilo principal.
 */
@OptIn(UnstableApi::class)
class PlaybackEngine(context: Context) {

    data class State(
        val isPlaying: Boolean = false,
        val isBuffering: Boolean = false,
        val positionMs: Long = 0,
        val durationMs: Long = 0,
        val bufferedMs: Long = 0,
        val videoWidth: Int = 0,
        val videoHeight: Int = 0,
        val error: String? = null,
    )

    private class Request(val url: String, val height: Int)

    private val appContext = context.applicationContext
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    // Reanuda con 1 s cargado (2,5 s tras un corte real) en lugar de los 2,5 s / 5 s por defecto:
    // arrastrar la barra espera menos. El búfer máximo no cambia.
    private val player = ExoPlayer.Builder(appContext)
        .setLoadControl(
            DefaultLoadControl.Builder()
                .setBufferDurationsMs(MIN_BUFFER_MS, MAX_BUFFER_MS, PLAYBACK_BUFFER_MS, REBUFFER_PLAYBACK_MS)
                .build()
        )
        .build()
    private val _state = MutableStateFlow(State())
    val state: StateFlow<State> = _state

    private var request: Request? = null
    private var loadJob: Job? = null

    /** Tras un error se reanaliza y se reintenta una vez (las URLs caducan a las ~6 h). */
    private var retried = false
    private var error: String? = null

    init {
        player.addListener(object : Player.Listener {
            override fun onEvents(player: Player, events: Player.Events) = publish()

            override fun onVideoSizeChanged(videoSize: VideoSize) = publish()

            override fun onPlaybackStateChanged(playbackState: Int) {
                if (playbackState == Player.STATE_READY) retried = false
            }

            override fun onPlayerError(e: PlaybackException) {
                Log.w(TAG, "Error de reproducción: ${e.errorCodeName}", e)
                val current = request
                if (current != null && !retried) {
                    retried = true
                    YouTubeAnalysis.discard(appContext, current.url)
                    start(current, player.currentPosition)
                } else {
                    error = DownloadEvents.cleanError(e.message ?: e.errorCodeName)
                    publish()
                }
            }
        })
        scope.launch {
            while (true) {
                delay(POSITION_INTERVAL_MS)
                if (player.isPlaying) publish()
            }
        }
    }

    /** Enlaza el video con una superficie de dibujo (la vista de Flutter). */
    fun attach(view: android.view.TextureView) = player.setVideoTextureView(view)

    fun detach(view: android.view.TextureView) = player.clearVideoTextureView(view)

    /** Reproduce [url] con la calidad [height] (0 = la mayor) desde [startMs]. */
    fun load(url: String, height: Int, startMs: Long = 0) {
        retried = false
        start(Request(url, height), startMs)
    }

    fun play() = player.play()

    fun pause() = player.pause()

    /** Detiene la reproducción y descarta el video cargado (al salir de su pantalla). */
    fun stop() {
        loadJob?.cancel()
        request = null
        player.stop()
        player.clearMediaItems()
    }

    fun seekTo(positionMs: Long) = player.seekTo(positionMs)

    fun release() {
        scope.cancel()
        player.release()
    }

    private fun start(next: Request, startMs: Long) {
        request = next
        error = null
        loadJob?.cancel()
        loadJob = scope.launch {
            try {
                val analysis = withContext(Dispatchers.IO) {
                    YouTubeAnalysis.cached(appContext, next.url) ?: YouTubeAnalysis.analyze(appContext, next.url)
                }
                val tracks = StreamSelector.select(StreamSelector.formatsOf(analysis), next.height, withVideo = true)
                player.setMediaSource(MergingMediaSource(sourceOf(tracks.video!!), sourceOf(tracks.audio)), startMs)
                player.prepare()
                player.playWhenReady = true
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                Log.w(TAG, "No se pudo cargar el video", e)
                error = DownloadEvents.cleanError(e.message)
                publish()
            }
        }
    }

    private fun sourceOf(track: StreamSelector.Track): MediaSource {
        val http = DefaultHttpDataSource.Factory()
            .setUserAgent(YouTubeExtractor.USER_AGENT)
            .setConnectTimeoutMs(15_000)
            .setReadTimeoutMs(20_000)
        val factory = DataSource.Factory { ChunkedHttpDataSource(http.createDataSource(), track.size) }
        return ProgressiveMediaSource.Factory(factory).createMediaSource(MediaItem.fromUri(track.url))
    }

    private fun publish() {
        _state.value = State(
            isPlaying = player.isPlaying,
            isBuffering = player.playbackState == Player.STATE_BUFFERING,
            positionMs = player.currentPosition.coerceAtLeast(0),
            durationMs = player.duration.takeIf { it != C.TIME_UNSET } ?: 0,
            bufferedMs = player.bufferedPosition.coerceAtLeast(0),
            videoWidth = player.videoSize.width,
            videoHeight = player.videoSize.height,
            error = error,
        )
    }

    private companion object {
        const val POSITION_INTERVAL_MS = 500L
        const val MIN_BUFFER_MS = 50_000
        const val MAX_BUFFER_MS = 50_000
        const val PLAYBACK_BUFFER_MS = 1_000
        const val REBUFFER_PLAYBACK_MS = 2_500
    }
}
