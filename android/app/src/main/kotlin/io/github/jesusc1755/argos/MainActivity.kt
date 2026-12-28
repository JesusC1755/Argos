package io.github.jesusc1755.argos

import android.app.Activity
import android.content.ActivityNotFoundException
import android.app.PictureInPictureParams
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.os.Build
import android.provider.DocumentsContract
import android.util.Log
import android.util.Rational
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import io.github.jesusc1755.argos.playback.PlaybackEngine
import io.github.jesusc1755.argos.playback.PlayerViewFactory
import io.github.jesusc1755.argos.update.GitHubReleases
import io.github.jesusc1755.argos.update.UpdateInstaller
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancel
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.InputStream

private const val TAG = "Argos"

class MainActivity : FlutterActivity() {
    // Análisis y tareas cortas del motor; las descargas corren en DownloadService.
    private val engineScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val mainScope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private var progressJob: Job? = null
    private var playerStateJob: Job? = null

    /** Flutter pide entrar solo en ventana flotante al salir de la app (hay un video a la vista). */
    private var pipAutoEnter = false
    private var pipEvents: EventChannel.EventSink? = null

    private val updater by lazy { UpdateInstaller(this) }
    private var updateProgress: EventChannel.EventSink? = null

    /** En ventana flotante y sin haberla expandido: si la actividad se detiene es que se cerró con la X. */
    private var pipDismissable = false
    private val playback by lazy { PlaybackEngine.get(this) }

    private val FOLDER_CHANNEL = "io.github.jesusc1755.argos/folder_picker"
    private val ENGINE_CHANNEL = "io.github.jesusc1755.argos/engine"
    private val PROGRESS_CHANNEL = "io.github.jesusc1755.argos/download_progress"

    private val PLAYER_CHANNEL = "io.github.jesusc1755.argos/player"
    private val PLAYER_STATE_CHANNEL = "io.github.jesusc1755.argos/player_state"

    private val UPDATER_CHANNEL = "io.github.jesusc1755.argos/updater"
    private val UPDATE_PROGRESS_CHANNEL = "io.github.jesusc1755.argos/update_progress"

    private val PIP_CHANNEL = "io.github.jesusc1755.argos/pip"
    private val PIP_STATE_CHANNEL = "io.github.jesusc1755.argos/pip_state"

    private val PERMISSIONS_CHANNEL = "io.github.jesusc1755.argos/permissions"
    private val SHARE_CHANNEL = "io.github.jesusc1755.argos/share"
    private val LINKS_CHANNEL = "io.github.jesusc1755.argos/links"

    private val FILE_CHANNEL = "io.github.jesusc1755/argos/file_picker"

    private val PICK_FOLDER_REQUEST_CODE = 8844
    private var pendingFolderResult: MethodChannel.Result? = null
    private val PICK_FILE_REQUEST_CODE = 8845
    private val MAX_PICKED_TEXT_BYTES = 5 * 1024 * 1024
    private var pendingFileResult: MethodChannel.Result? = null
    private val appPermissions = AppPermissions(this)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        engineScope.launch {
            cleanStaleWorkDirs()
            YouTubeAnalysis.cleanExpired(applicationContext)
        }

        // 1. Canal de carpetas de destino (SAF)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FOLDER_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickFolder" -> pickFolder(call.argument<String>("initialUri"), result)
                "getDefaultDestination" -> result.success(MediaExporter.defaultDisplayPath)
                "checkTreeAccess" -> {
                    val uri = call.argument<String>("uri")
                    result.success(uri != null && MediaExporter.hasTreeAccess(applicationContext, uri))
                }
                "openFolder" -> result.success(openFolder(call.argument<String>("treeUri"), call.argument<String>("subdir")))
                "releaseUnusedFolders" -> {
                    val keep = call.argument<List<String>>("keep").orEmpty().map(Uri::parse).toSet()
                    MediaExporter.releaseUnusedTreePermissions(applicationContext, keep)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        // 1b. Selector de archivos de texto (suscripciones de Takeout)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FILE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickText" -> pickText(result)
                else -> result.notImplemented()
            }
        }

        // 2. Canal de permisos (almacenamiento, notificaciones y batería)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PERMISSIONS_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(appPermissions.status())
                "request" -> appPermissions.request(
                    call.argument<String>("name") ?: "",
                    call.argument<Boolean>("openSettings") ?: false,
                    result,
                )
                else -> result.notImplemented()
            }
        }

        // 3. Canal de streaming de progreso de descarga
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, PROGRESS_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                // Reenvía a Flutter el estado que publica DownloadService (cada evento lleva su "id").
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    progressJob?.cancel()
                    progressJob = mainScope.launch {
                        DownloadStateHolder.state.collect { snapshot ->
                            if (snapshot != null && events != null) {
                                events.success(snapshot.event)
                                DownloadStateHolder.markDelivered(snapshot)
                            }
                        }
                    }
                }

                override fun onCancel(arguments: Any?) {
                    progressJob?.cancel()
                    progressJob = null
                }
            }
        )

        // 4. Reproductor
        configurePlayer(flutterEngine)
        configurePictureInPicture(flutterEngine)
        configureShare(flutterEngine)
        configureLinks(flutterEngine)
        configureUpdater(flutterEngine)

        // 5. Canal del motor: análisis y descarga de YouTube
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ENGINE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "analyzeUrl" -> {
                    val url = call.argument<String>("url")
                    if (url.isNullOrEmpty()) {
                        result.error("INVALID_URL", "URL vacía", null)
                        return@setMethodCallHandler
                    }

                    engineScope.launch {
                        try {
                            val started = System.currentTimeMillis()
                            val analysis = YouTubeAnalysis.cachedOrAnalyze(applicationContext, url)
                            val source = if (analysis.fromCache) "caché" else "NewPipeExtractor"
                            Log.i(TAG, "Análisis desde $source: ${System.currentTimeMillis() - started} ms")
                            withContext(Dispatchers.Main) {
                                result.success(mapOf("json" to analysis.json, "fromCache" to analysis.fromCache))
                            }
                        } catch (e: Throwable) {
                            val code = if (e is YouTubeExtractor.VerificationRequired) {
                                Log.i(TAG, "Análisis: YouTube pidió verificar la reproducción")
                                "YOUTUBE_VERIFICATION_REQUIRED"
                            } else "ANALYZE_ERROR"
                            withContext(Dispatchers.Main) {
                                result.error(code, DownloadEvents.cleanError(e.message), null)
                            }
                        }
                    }
                }
                "search" -> runWebRequest(call.argument<String>("query"), result) { YouTubeWeb.search(it) }
                "searchMore" -> runWebRequest(call.argument<String>("token"), result) { YouTubeWeb.searchMore(it) }
                "suggestions" -> runWebRequest(call.argument<String>("query"), result) { YouTubeSuggestions.fetch(it) }
                "watchNext" -> runWebRequest(call.argument<String>("videoId"), result) { YouTubeWeb.watchNext(it) }
                "subtitleTracks" -> runWebRequest(call.argument<String>("videoId"), result) { YouTubeSubtitles.tracks(it) }
                "subtitleVtt" -> runWebRequest(call.argument<String>("url"), result) { YouTubeSubtitles.vtt(it) }
                "watchMore" -> runWebRequest(call.argument<String>("token"), result) { YouTubeWeb.watchMore(it) }
                "channelVideos" -> runWebRequest(call.argument<String>("channelId"), result) { YouTubeWeb.channelVideos(it) }
                "channelMore" -> runWebRequest(call.argument<String>("token"), result) { YouTubeWeb.channelMore(it) }
                "download" -> startDownload(call.arguments as? Map<*, *> ?: emptyMap<String, Any>(), result)
                "getActiveDownload" -> result.success(DownloadStateHolder.pendingSnapshot()?.event)
                else -> result.notImplemented()
            }
        }
    }

    /** Ejecuta una consulta web (búsqueda, sugerencias o canal) fuera del hilo principal y entrega el JSON crudo a Flutter. */
    private fun runWebRequest(argument: String?, result: MethodChannel.Result, request: (String) -> String) {
        if (argument.isNullOrBlank()) {
            result.error("INVALID_ARGS", "Falta el argumento de la consulta", null)
            return
        }
        runOnEngine(result, "SEARCH_ERROR") { request(argument) }
    }

    /** Ejecuta [work] fuera del hilo principal y responde a Flutter con su resultado o con el error. */
    private fun runOnEngine(result: MethodChannel.Result, errorCode: String, work: () -> Any?) {
        engineScope.launch {
            try {
                val value = work()
                withContext(Dispatchers.Main) { result.success(value) }
            } catch (e: Throwable) {
                withContext(Dispatchers.Main) { result.error(errorCode, DownloadEvents.cleanError(e.message), null) }
            }
        }
    }

    /** Reproductor: la vista de video, sus controles y el estado que se envía a Flutter. */
    private fun configurePlayer(flutterEngine: FlutterEngine) {
        flutterEngine.platformViewsController.registry
            .registerViewFactory(PlayerViewFactory.VIEW_TYPE, PlayerViewFactory { playback })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PLAYER_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "load" -> {
                    val url = call.argument<String>("url")
                    if (url.isNullOrEmpty()) {
                        result.error("INVALID_URL", "URL vacía", null)
                    } else {
                        val metadata = PlaybackEngine.Metadata(
                            title = call.argument<String>("title"),
                            artist = call.argument<String>("artist"),
                            artworkUrl = call.argument<String>("thumbnailUrl"),
                        )
                        playback.load(url, call.argument<Int>("height") ?: 0, call.argument<Number>("startMs")?.toLong() ?: 0L, metadata)
                        result.success(null)
                    }
                }
                "play" -> playback.play().also { result.success(null) }
                "pause" -> playback.pause().also { result.success(null) }
                "stop" -> playback.stop().also { result.success(null) }
                "keepScreenOn" -> {
                    val keep = call.argument<Boolean>("keep") == true
                    if (keep) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    result.success(null)
                }
                "seekTo" -> {
                    playback.seekTo(call.argument<Number>("positionMs")?.toLong() ?: 0L)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, PLAYER_STATE_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    playerStateJob?.cancel()
                    playerStateJob = mainScope.launch {
                        playback.state.collect { s ->
                            events?.success(
                                mapOf(
                                    "playing" to s.isPlaying,
                                    "buffering" to s.isBuffering,
                                    "ended" to s.isEnded,
                                    "position" to s.positionMs,
                                    "duration" to s.durationMs,
                                    "buffered" to s.bufferedMs,
                                    "width" to s.videoWidth,
                                    "height" to s.videoHeight,
                                    "error" to s.error,
                                    "verificationRequired" to s.verificationRequired,
                                )
                            )
                        }
                    }
                }

                override fun onCancel(arguments: Any?) {
                    playerStateJob?.cancel()
                    playerStateJob = null
                }
            }
        )
    }

    /** Abrir enlaces web fuera de la app (la descripción de un video los trae). Solo http y https. */
    private fun configureLinks(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LINKS_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "open" -> {
                    val uri = call.argument<String>("url")?.let { Uri.parse(it) }
                    if (uri == null || (uri.scheme != "http" && uri.scheme != "https")) {
                        result.success(false)
                    } else {
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW, uri))
                            result.success(true)
                        } catch (e: ActivityNotFoundException) {
                            result.success(false)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Compartir: Flutter dibuja el menú con [ShareTargets.list] y aquí se envía el texto a la app elegida. */
    private fun configureShare(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SHARE_CHANNEL).setMethodCallHandler { call, result ->
            val text = call.argument<String>("text")
            val subject = call.argument<String>("subject")
            when (call.method) {
                "targets" -> runOnEngine(result, "SHARE_ERROR") { ShareTargets.list(this) }
                "shareTo" -> {
                    val intent = call.argument<String>("id")?.let { id -> text?.let { ShareTargets.intentFor(id, it, subject) } }
                    if (intent == null) result.error("invalid_target", "No hay a dónde compartir", null) else sendOrFail(intent, result)
                }
                "shareText" ->
                    if (text.isNullOrEmpty()) result.error("invalid_text", "No hay nada que compartir", null)
                    else sendOrFail(ShareTargets.chooser(text, subject), result)
                else -> result.notImplemented()
            }
        }
    }

    private fun sendOrFail(intent: Intent, result: MethodChannel.Result) {
        try {
            startActivity(intent)
            result.success(null)
        } catch (e: ActivityNotFoundException) {
            result.error("share_failed", "La app ya no está disponible", null)
        }
    }

    /** Ventana flotante: Flutter decide si se entra sola al salir de la app o con un botón. */
    private fun configurePictureInPicture(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PIP_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "setAutoEnter" -> {
                    pipAutoEnter = call.argument<Boolean>("enabled") == true
                    result.success(null)
                }
                "enter" -> result.success(enterPictureInPicture())
                else -> result.notImplemented()
            }
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, PIP_STATE_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    pipEvents = events
                }

                override fun onCancel(arguments: Any?) {
                    pipEvents = null
                }
            }
        )
    }

    /** Pasa a ventana flotante con la proporción del video; falso si el sistema no puede. */
    private fun enterPictureInPicture(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val size = PlaybackEngine.existing()?.player?.videoSize
        val ratio = if (size != null && size.width > 0 && size.height > 0) size.width.toDouble() / size.height else 16.0 / 9
        // Android solo admite proporciones entre 1:2,39 y 2,39:1.
        val clamped = ratio.coerceIn(1 / 2.39, 2.39)
        val params = PictureInPictureParams.Builder().setAspectRatio(Rational((clamped * 1000).toInt(), 1000)).build()
        return try {
            enterPictureInPictureMode(params)
        } catch (e: IllegalStateException) {
            Log.w(TAG, "No se pudo entrar en ventana flotante: ${e.message}")
            false
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (pipAutoEnter && PlaybackEngine.existing()?.isPausedOrEnded != true) enterPictureInPicture()
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        if (isInPictureInPictureMode) {
            pipDismissable = true
            PlaybackEngine.existing()?.setAppVisible(true)
        }
        pipEvents?.success(isInPictureInPictureMode)
    }

    /** Expandir la ventana flotante vuelve a la app: ya no se puede "cerrar" desde ahí. */
    override fun onResume() {
        super.onResume()
        // Algunos sistemas reanudan la actividad dentro de la propia ventana flotante.
        if (!isInPictureInPictureMode) pipDismissable = false
    }

    /** Actualizaciones de la app: consulta de GitHub, descarga del APK e instalación. */
    private fun configureUpdater(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATER_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "installedVersion" -> result.success(updater.installedVersion())
                "supportedAbis" -> result.success(Build.SUPPORTED_ABIS.toList())
                "releasePage" -> runOnEngine(result, "UPDATE_ERROR") {
                    GitHubReleases.page(call.argument<Int>("page") ?: 1, call.argument<Int>("size") ?: 100)
                }
                "fetchChecksums" -> runOnEngine(result, "UPDATE_ERROR") {
                    GitHubReleases.checksums(call.argument<String>("tag").orEmpty())
                }
                "installUpdate" -> mainScope.launch {
                    try {
                        val status = updater.install(
                            call.argument<String>("tag").orEmpty(),
                            call.argument<String>("version").orEmpty(),
                            call.argument<String>("apkName").orEmpty(),
                            call.argument<String>("sha256").orEmpty(),
                        ) { percent -> updateProgress?.success(percent) }
                        result.success(status)
                    } catch (e: CancellationException) {
                        throw e
                    } catch (e: Exception) {
                        result.error("UPDATE_ERROR", DownloadEvents.cleanError(e.message), null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATE_PROGRESS_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    updateProgress = events
                }

                override fun onCancel(arguments: Any?) {
                    updateProgress = null
                }
            }
        )
    }

    private fun startDownload(args: Map<*, *>, result: MethodChannel.Result) {
        val id = args["id"] as? String
        val url = args["url"] as? String ?: ""
        if (id.isNullOrEmpty() || url.isEmpty()) {
            result.error("INVALID_ARGS", "Faltan el id o la URL de la descarga", null)
            return
        }
        val initial = mapOf("status" to "downloading", "progress" to 0.0, "step" to "Preparando descarga…")
        if (!DownloadStateHolder.tryBegin(id, initial)) {
            result.error("BUSY", "Ya hay una descarga en curso", null)
            return
        }
        try {
            DownloadService.start(
                applicationContext,
                DownloadService.Params(
                    id = id,
                    url = url,
                    baseName = (args["baseName"] as? String)?.takeIf { it.isNotBlank() } ?: "video",
                    height = (args["height"] as? Number)?.toInt() ?: 0,
                    isAudioOnly = args["isAudioOnly"] as? Boolean ?: false,
                    audioFormat = args["audioFormat"] as? String ?: "mp3",
                    treeUri = args["treeUri"] as? String,
                    subdir = args["subdir"] as? String,
                ),
            )
            // La descarga corre en DownloadService; el resultado llega por el EventChannel.
            result.success(true)
        } catch (e: Exception) {
            DownloadStateHolder.update(id, mapOf("status" to "error", "error" to "No se pudo iniciar la descarga: ${e.message}"))
            result.error("START_ERROR", "No se pudo iniciar la descarga: ${e.message}", null)
        }
    }

    /** Quita lo que dejó una descarga interrumpida y los análisis caducados. */
    private fun cleanStaleWorkDirs() {
        val active = DownloadStateHolder.activeId
        DownloadService.workRoot(applicationContext).listFiles()?.forEach { dir ->
            if (dir.name != active) dir.deleteRecursively()
        }
    }

    /** Con la app a la vista se decodifica el video; en segundo plano solo suena el audio. */
    override fun onStart() {
        super.onStart()
        PlaybackEngine.existing()?.setAppVisible(true)
    }

    override fun onStop() {
        // Cerrar la ventana flotante con la X detiene la actividad: se pausa el video.
        if (pipDismissable) PlaybackEngine.existing()?.pause()
        PlaybackEngine.existing()?.setAppVisible(false)
        super.onStop()
    }

    /** La interfaz de Flutter muere con la actividad, así que la reproducción también termina. */
    override fun onDestroy() {
        progressJob?.cancel()
        playerStateJob?.cancel()
        PlaybackEngine.existing()?.stop()
        mainScope.cancel()
        engineScope.cancel()
        super.onDestroy()
    }

    /** Abre la carpeta en el primer explorador de archivos que acepte alguno de los intents. */
    private fun openFolder(treeUri: String?, subdir: String?): Boolean {
        val intents = try {
            MediaExporter.openFolderIntents(treeUri, subdir)
        } catch (e: Exception) {
            Log.w(TAG, "URI de carpeta inválido: ${e.message}")
            return false
        }
        for (intent in intents) {
            try {
                startActivity(intent)
                return true
            } catch (_: ActivityNotFoundException) {
            } catch (e: SecurityException) {
                Log.w(TAG, "Sin permiso para abrir ${intent.data}: ${e.message}")
            }
        }
        return false
    }

    /** Selector de carpetas del sistema (SAF); [initialUri] abre el selector en la carpeta actual. */
    private fun pickFolder(initialUri: String?, result: MethodChannel.Result) {
        if (pendingFolderResult != null) {
            result.error("ALREADY_ACTIVE", "Un selector ya está activo", null)
            return
        }
        pendingFolderResult = result
        try {
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                flags = Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                if (initialUri != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val tree = Uri.parse(initialUri)
                    val document = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
                    putExtra(DocumentsContract.EXTRA_INITIAL_URI, document)
                }
            }
            startActivityForResult(intent, PICK_FOLDER_REQUEST_CODE)
        } catch (e: Exception) {
            pendingFolderResult?.error("INTENT_ERROR", e.message, null)
            pendingFolderResult = null
        }
    }

    /** Selector de archivos del sistema; devuelve el texto del elegido, o null si se cancela. */
    private fun pickText(result: MethodChannel.Result) {
        if (pendingFileResult != null) {
            result.error("ALREADY_ACTIVE", "Un selector ya está activo", null)
            return
        }
        pendingFileResult = result
        try {
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                // Los exploradores dan al CSV tipos distintos; se deja elegir cualquiera y Dart lo valida.
                type = "*/*"
            }
            startActivityForResult(intent, PICK_FILE_REQUEST_CODE)
        } catch (e: Exception) {
            pendingFileResult?.error("INTENT_ERROR", e.message, null)
            pendingFileResult = null
        }
    }

    private fun readLimitedText(input: InputStream): String {
        val out = ByteArrayOutputStream()
        val buffer = ByteArray(8192)
        while (true) {
            val read = input.read(buffer)
            if (read < 0) break
            out.write(buffer, 0, read)
            if (out.size() > MAX_PICKED_TEXT_BYTES) throw IOException("El archivo es demasiado grande")
        }
        return out.toString(Charsets.UTF_8.name())
    }

    private fun deliverPickedText(uri: Uri?) {
        val result = pendingFileResult ?: return
        pendingFileResult = null
        if (uri == null) {
            result.success(null)
            return
        }
        // Se lee fuera del hilo principal; un archivo enorme no puede ser el CSV de suscripciones.
        engineScope.launch {
            try {
                val text = contentResolver.openInputStream(uri)?.use(::readLimitedText)
                    ?: throw IOException("No se pudo abrir el archivo")
                withContext(Dispatchers.Main) { result.success(text) }
            } catch (e: Exception) {
                withContext(Dispatchers.Main) { result.error("READ_ERROR", e.message, null) }
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        appPermissions.onRequestPermissionsResult(requestCode, grantResults)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == PICK_FILE_REQUEST_CODE) {
            deliverPickedText(if (resultCode == Activity.RESULT_OK) data?.data else null)
            return
        }
        if (requestCode != PICK_FOLDER_REQUEST_CODE) return

        val uri: Uri? = if (resultCode == Activity.RESULT_OK) data?.data else null
        if (uri == null) {
            pendingFolderResult?.success(null)
        } else {
            try {
                contentResolver.takePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                )
                pendingFolderResult?.success(
                    mapOf("uri" to uri.toString(), "path" to MediaExporter.displayPathForTree(uri))
                )
            } catch (e: SecurityException) {
                pendingFolderResult?.error("PERMISSION_ERROR", "No se pudo obtener acceso a la carpeta: ${e.message}", null)
            }
        }
        pendingFolderResult = null
    }
}
