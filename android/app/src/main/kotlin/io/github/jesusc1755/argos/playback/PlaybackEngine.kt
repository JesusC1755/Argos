package io.github.jesusc1755.argos.playback

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.Log
import androidx.annotation.OptIn
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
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
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

private const val TAG = "Argos"

/**
 * Reproduce un video de YouTube sin anuncios: video H.264 y audio AAC por separado, que ExoPlayer
 * une al reproducir. Es único en todo el proceso ([get]): la actividad lo controla y
 * [PlaybackService] lo expone como sesión multimedia, de modo que el audio sigue con la app en
 * segundo plano o la pantalla apagada. Usar siempre desde el hilo principal.
 */
@OptIn(UnstableApi::class)
class PlaybackEngine private constructor(context: Context) {

    data class State(
        val isPlaying: Boolean = false,
        val isBuffering: Boolean = false,
        val isEnded: Boolean = false,
        val positionMs: Long = 0,
        val durationMs: Long = 0,
        val bufferedMs: Long = 0,
        val videoWidth: Int = 0,
        val videoHeight: Int = 0,
        val error: String? = null,
        val verificationRequired: Boolean = false,
    )

    /** Lo que muestra la notificación de la sesión multimedia. */
    class Metadata(val title: String?, val artist: String?, val artworkUrl: String?)

    private class Request(val url: String, val height: Int, val metadata: Metadata?)

    private val appContext = context.applicationContext
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    // Reanuda con 1 s cargado (2,5 s tras un corte real) en lugar de los 2,5 s / 5 s por defecto:
    // arrastrar la barra espera menos. El búfer máximo no cambia.
    // Foco de audio (una llamada pausa), pausa al desconectar los auriculares y CPU y wifi activos
    // mientras suena con la pantalla apagada.
    val player: ExoPlayer = ExoPlayer.Builder(appContext)
        .setLoadControl(
            DefaultLoadControl.Builder()
                .setBufferDurationsMs(MIN_BUFFER_MS, MAX_BUFFER_MS, PLAYBACK_BUFFER_MS, REBUFFER_PLAYBACK_MS)
                .build()
        )
        .setAudioAttributes(
            AudioAttributes.Builder().setUsage(C.USAGE_MEDIA).setContentType(C.AUDIO_CONTENT_TYPE_MOVIE).build(),
            true,
        )
        .setHandleAudioBecomingNoisy(true)
        .setWakeMode(C.WAKE_MODE_NETWORK)
        .build()
    private val _state = MutableStateFlow(State())
    val state: StateFlow<State> = _state

    private var request: Request? = null
    private var loadJob: Job? = null

    /** La superficie donde se dibuja el video; null si ninguna vista lo muestra. El video solo se decodifica si hay dónde dibujarlo. */
    private var surface: android.view.TextureView? = null
    private var appVisible = true

    /**
     * El usuario dejó el video en pausa o este terminó. Sin nada cargado (`IDLE`) no cuenta: es el
     * tramo en que se analiza el video recién abierto, y ahí también debe abrirse la ventana flotante.
     * `player.isPlaying` no sirve para esto: es falso mientras carga o se recupera de un corte.
     */
    val isPausedOrEnded: Boolean
        get() = when (player.playbackState) {
            Player.STATE_ENDED -> true
            Player.STATE_IDLE -> false
            else -> !player.playWhenReady
        }

    /** Tras un error se reanaliza y se reintenta una vez (las URLs caducan a las ~6 h). */
    private var retried = false
    private var error: String? = null
    private var verificationRequired = false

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

    /** Enlaza el video con una superficie de dibujo (la vista de Flutter); sustituye a la anterior. */
    fun attach(view: android.view.TextureView) {
        player.setVideoTextureView(view)
        surface = view
        updateVideoEnabled()
    }

    /** Suelta [view]. Si el video ya pasó a otra superficie, no toca nada: el orden en que Flutter crea y destruye las vistas no importa. */
    fun detach(view: android.view.TextureView) {
        if (surface !== view) return
        player.clearVideoTextureView(view)
        surface = null
        updateVideoEnabled()
    }

    /** Falso cuando la app no se ve (segundo plano): se deja de decodificar el video. */
    fun setAppVisible(visible: Boolean) {
        appVisible = visible
        updateVideoEnabled()
    }

    /** Reproduce [url] con la calidad [height] (0 = la mayor) desde [startMs]. */
    fun load(url: String, height: Int, startMs: Long = 0, metadata: Metadata? = null) {
        retried = false
        appContext.startService(Intent(appContext, PlaybackService::class.java))
        start(Request(url, height, metadata), startMs)
    }

    fun play() = player.play()

    fun pause() = player.pause()

    /** Detiene la reproducción, descarta el video cargado y cierra la notificación. */
    fun stop() {
        loadJob?.cancel()
        request = null
        error = null
        verificationRequired = false
        player.stop()
        player.clearMediaItems()
        appContext.stopService(Intent(appContext, PlaybackService::class.java))
    }

    fun seekTo(positionMs: Long) = player.seekTo(positionMs)

    private fun updateVideoEnabled() {
        val enabled = surface != null && appVisible
        player.trackSelectionParameters = player.trackSelectionParameters.buildUpon()
            .setTrackTypeDisabled(C.TRACK_TYPE_VIDEO, !enabled)
            .build()
    }

    private fun start(next: Request, startMs: Long) {
        request = next
        error = null
        verificationRequired = false
        loadJob?.cancel()
        loadJob = scope.launch {
            try {
                val analysis = withContext(Dispatchers.IO) {
                    YouTubeAnalysis.cachedOrAnalyze(appContext, next.url).json
                }
                val tracks = StreamSelector.select(StreamSelector.formatsOf(analysis), next.height, withVideo = true)
                player.setMediaSource(MergingMediaSource(sourceOf(tracks.video!!, next.metadata), sourceOf(tracks.audio)), startMs)
                player.prepare()
                player.playWhenReady = true
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                Log.w(TAG, "No se pudo cargar el video", e)
                error = DownloadEvents.cleanError(e.message)
                verificationRequired = e is YouTubeExtractor.VerificationRequired
                publish()
            }
        }
    }

    /** [metadata] va en el `MediaItem` del primer origen, que es el que representa al conjunto. */
    private fun sourceOf(track: StreamSelector.Track, metadata: Metadata? = null): MediaSource {
        val http = DefaultHttpDataSource.Factory()
            .setUserAgent(YouTubeExtractor.USER_AGENT)
            .setConnectTimeoutMs(15_000)
            .setReadTimeoutMs(20_000)
        val factory = DataSource.Factory { ChunkedHttpDataSource(http.createDataSource(), track.size) }
        val item = MediaItem.Builder().setUri(track.url)
        if (metadata != null) {
            item.setMediaMetadata(
                MediaMetadata.Builder()
                    .setTitle(metadata.title)
                    .setArtist(metadata.artist)
                    .setArtworkUri(metadata.artworkUrl?.let(Uri::parse))
                    .build()
            )
        }
        return ProgressiveMediaSource.Factory(factory).createMediaSource(item.build())
    }

    private fun publish() {
        _state.value = State(
            isPlaying = player.isPlaying,
            isBuffering = player.playbackState == Player.STATE_BUFFERING,
            isEnded = player.playbackState == Player.STATE_ENDED,
            positionMs = player.currentPosition.coerceAtLeast(0),
            durationMs = player.duration.takeIf { it != C.TIME_UNSET } ?: 0,
            bufferedMs = player.bufferedPosition.coerceAtLeast(0),
            videoWidth = player.videoSize.width,
            videoHeight = player.videoSize.height,
            error = error,
            verificationRequired = verificationRequired,
        )
    }

    companion object {
        @Volatile
        private var instance: PlaybackEngine? = null

        fun get(context: Context): PlaybackEngine =
            instance ?: synchronized(this) { instance ?: PlaybackEngine(context.applicationContext).also { instance = it } }

        /** El motor si ya se creó; no lo crea. */
        fun existing(): PlaybackEngine? = instance

        private const val POSITION_INTERVAL_MS = 500L
        private const val MIN_BUFFER_MS = 50_000
        private const val MAX_BUFFER_MS = 50_000
        private const val PLAYBACK_BUFFER_MS = 1_000
        private const val REBUFFER_PLAYBACK_MS = 2_500
    }
}
