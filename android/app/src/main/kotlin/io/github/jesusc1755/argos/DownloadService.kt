package io.github.jesusc1755.argos

import android.Manifest
import android.annotation.SuppressLint
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.ServiceCompat
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import org.json.JSONObject
import java.io.File
import java.io.IOException

private const val TAG = "Argos"

/**
 * Servicio en primer plano que ejecuta la descarga: sigue funcionando si el usuario cambia
 * de app o apaga la pantalla, muestra el progreso en una notificación con botón "Cancelar"
 * y publica cada evento en [DownloadStateHolder] para que Flutter lo reciba.
 */
class DownloadService : Service() {

    data class Params(
        val id: String,
        val url: String,
        val baseName: String,
        val height: Int,
        val isAudioOnly: Boolean,
        val audioFormat: String,
        val treeUri: String?,
        /** Subcarpeta de `Download/` cuando no hay [treeUri]. */
        val subdir: String?,
    )

    companion object {
        private const val ACTION_START = "io.github.jesusc1755.argos.action.START"
        private const val ACTION_CANCEL = "io.github.jesusc1755.argos.action.CANCEL"

        private const val CHANNEL_PROGRESS = "downloads_progress"
        private const val CHANNEL_RESULT = "downloads_result"
        private const val NOTIFICATION_PROGRESS = 4100
        private const val NOTIFICATION_RESULT = 4101
        private const val WAKE_LOCK_TIMEOUT_MS = 3L * 60 * 60 * 1000
        private const val NOTIFY_INTERVAL_MS = 700L

        /** Carpeta privada donde se descarga antes de exportar al destino final. */
        fun workRoot(context: Context) = File(context.cacheDir, "downloads")

        fun start(context: Context, p: Params) {
            val intent = Intent(context, DownloadService::class.java).apply {
                action = ACTION_START
                putExtra("id", p.id)
                putExtra("url", p.url)
                putExtra("baseName", p.baseName)
                putExtra("height", p.height)
                putExtra("isAudioOnly", p.isAudioOnly)
                putExtra("audioFormat", p.audioFormat)
                putExtra("treeUri", p.treeUri)
                putExtra("subdir", p.subdir)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun cancel(context: Context) {
            context.startService(Intent(context, DownloadService::class.java).setAction(ACTION_CANCEL))
        }
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var current: Params? = null

    @Volatile
    private var cancelRequested = false

    @Volatile
    private var timeoutReached = false
    private var wakeLock: PowerManager.WakeLock? = null
    private var lastNotifyAt = 0L
    private var lastStatus: String? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> handleStart(intent)
            ACTION_CANCEL -> requestCancel()
            else -> if (current == null) stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun handleStart(intent: Intent) {
        val params = Params(
            id = intent.getStringExtra("id") ?: return stopSelf(),
            url = intent.getStringExtra("url") ?: return stopSelf(),
            baseName = intent.getStringExtra("baseName") ?: "video",
            height = intent.getIntExtra("height", 0),
            isAudioOnly = intent.getBooleanExtra("isAudioOnly", false),
            audioFormat = intent.getStringExtra("audioFormat") ?: "mp3",
            treeUri = intent.getStringExtra("treeUri"),
            subdir = intent.getStringExtra("subdir"),
        )

        createChannels()
        // Debe llamarse en los primeros segundos tras startForegroundService.
        ServiceCompat.startForeground(
            this,
            NOTIFICATION_PROGRESS,
            buildProgressNotification(params.baseName, null),
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC else 0,
        )

        if (current != null) {
            Log.w(TAG, "Ya hay una descarga en curso; se ignora ${params.id}")
            return
        }
        current = params
        cancelRequested = false
        timeoutReached = false
        acquireWakeLock()

        scope.launch {
            try {
                runDownload(params)
            } finally {
                releaseWakeLock()
                current = null
                ServiceCompat.stopForeground(this@DownloadService, ServiceCompat.STOP_FOREGROUND_REMOVE)
                stopSelf()
            }
        }
    }

    private suspend fun runDownload(p: Params) {
        val workDir = File(workRoot(this), p.id).apply { mkdirs() }
        try {
            val output = downloadWithRetry(p, workDir)
            if (cancelRequested) throw DownloadCancelledException()

            emit(p, mapOf("status" to "processing", "progress" to 99.0, "step" to "Guardando en la carpeta de destino…"))
            val exportStarted = System.currentTimeMillis()
            val exported = MediaExporter.export(applicationContext, output, p.treeUri, p.subdir)
            Log.i(
                TAG,
                "Archivo exportado en ${System.currentTimeMillis() - exportStarted} ms " +
                    "(${output.length() / 1_048_576} MB): ${exported.displayPath}",
            )

            emit(
                p,
                mapOf(
                    "status" to "completed",
                    "progress" to 100.0,
                    "filePath" to exported.displayPath,
                    "uri" to exported.uri.toString(),
                    "step" to "¡Descarga Exitosa!",
                )
            )
        } catch (e: Throwable) {
            if (timeoutReached) {
                emit(p, mapOf("status" to "error", "error" to "Android detuvo la descarga por superar el tiempo máximo en segundo plano."))
            } else if (cancelRequested || e is DownloadCancelledException) {
                emit(p, mapOf("status" to "cancelled", "step" to "Descarga cancelada"))
            } else {
                Log.w(TAG, "Descarga fallida", e)
                emit(p, mapOf("status" to "error", "error" to DownloadEvents.cleanError(e.message)))
            }
        } finally {
            workDir.deleteRecursively()
        }
    }

    private val isCancelled: () -> Boolean = { cancelRequested }

    /**
     * Usa el análisis guardado al analizar el enlace. Si falla (URLs caducadas u otro error),
     * lo descarta y vuelve a intentarlo una vez con un análisis nuevo.
     */
    private suspend fun downloadWithRetry(p: Params, workDir: File): File {
        val cached = YouTubeAnalysis.cached(applicationContext, p.url)
        if (cached == null) return download(p, YouTubeAnalysis.analyze(applicationContext, p.url), workDir)
        try {
            return download(p, cached, workDir)
        } catch (e: DownloadCancelledException) {
            throw e
        } catch (e: Exception) {
            if (cancelRequested) throw DownloadCancelledException()
            Log.w(TAG, "Descarga con el análisis guardado falló; se analiza de nuevo: ${e.message?.take(300)}")
            YouTubeAnalysis.discard(applicationContext, p.url)
            workDir.listFiles()?.forEach { it.deleteRecursively() }
            emit(p, mapOf("status" to "downloading", "progress" to 0.0, "step" to "Reintentando descarga…"))
            return download(p, YouTubeAnalysis.analyze(applicationContext, p.url), workDir)
        }
    }

    /** HTTP directo de las pistas elegidas y unión (o conversión de audio) con [MediaTools]. */
    private suspend fun download(p: Params, analysisJson: String, workDir: File): File {
        val formats = JSONObject(analysisJson).getJSONArray("formats").let { list -> (0 until list.length()).map { list.getJSONObject(it) } }
        val audio = formats
            .filter { it.optString("vcodec") == "none" && it.optString("acodec").startsWith("mp4a") }
            .sortedWith(
                compareByDescending<JSONObject> { it.optBoolean("audio_is_default", true) }
                    .thenByDescending { it.optDouble("tbr", 0.0) }
            )
            .firstOrNull() ?: throw IOException("Sin pista de audio AAC")

        val partsDir = File(workDir, "parts")
        val audioPart = DirectDownloader.Part(audio.getString("url"), File(partsDir, "audio.m4a"), audio.optLong("filesize"))
        var videoPart: DirectDownloader.Part? = null
        if (!p.isAudioOnly) {
            // Resolución "estándar" = lado menor (1080 en 1920x1080 y en 1080x1920), como en Dart.
            fun res(f: JSONObject) = minOf(f.optInt("width"), f.optInt("height"))
            val videos = formats.filter { it.optString("vcodec").startsWith("avc1") && it.optString("acodec") == "none" }
            val target = if (p.height > 0) p.height else 1080
            val video = videos.filter { res(it) <= target }
                .maxWithOrNull(compareBy<JSONObject>({ res(it) }, { it.optDouble("tbr", 0.0) }))
                ?: videos.minByOrNull { res(it) }
                ?: throw IOException("Sin pista de vídeo H.264")
            videoPart = DirectDownloader.Part(video.getString("url"), File(partsDir, "video.mp4"), video.optLong("filesize"))
        }

        val started = System.currentTimeMillis()
        DirectDownloader(YouTubeExtractor.USER_AGENT, isCancelled)
            .download(listOfNotNull(videoPart, audioPart)) { progress ->
                val percent = if (progress.total > 0) progress.downloaded * 100.0 / progress.total else 0.0
                val eta = if (progress.total > 0 && progress.bytesPerSecond > 0) {
                    ((progress.total - progress.downloaded) / progress.bytesPerSecond).toLong()
                } else {
                    -1L
                }
                emit(p, DownloadEvents.downloading(percent, DownloadEvents.formatSpeed(progress.bytesPerSecond), eta))
            }
        val elapsedMs = (System.currentTimeMillis() - started).coerceAtLeast(1)
        val bytes = listOfNotNull(videoPart, audioPart).sumOf { it.dest.length() }
        Log.i(TAG, "Descarga directa: $elapsedMs ms, %.1f MB/s".format(bytes / 1_048_576.0 / (elapsedMs / 1000.0)))

        return if (videoPart == null) {
            emit(p, DownloadEvents.processing("Convirtiendo audio…"))
            MediaTools.convertAudio(audioPart.dest, workDir, p.baseName, p.audioFormat, isCancelled)
        } else {
            emit(p, DownloadEvents.processing("Uniendo pistas de audio y video…"))
            MediaTools.mux(listOf(videoPart.dest, audioPart.dest), workDir, p.baseName, isCancelled)
        }
    }

    private fun requestCancel() {
        if (current == null) return stopSelfIfIdle()
        cancelRequested = true
    }

    private fun stopSelfIfIdle() {
        if (current == null) stopSelf()
    }

    /** Android 15+: límite de tiempo de los servicios dataSync. */
    override fun onTimeout(startId: Int, fgsType: Int) {
        Log.w(TAG, "Tiempo máximo del servicio en primer plano alcanzado")
        timeoutReached = true
        requestCancel()
    }

    override fun onDestroy() {
        scope.cancel()
        releaseWakeLock()
        super.onDestroy()
    }

    // --- Estado y notificaciones ----------------------------------------------------------

    private fun emit(p: Params, event: Map<String, Any?>) {
        DownloadStateHolder.update(p.id, event)
        val status = event["status"] as? String
        when (status) {
            "completed", "error" -> showResultNotification(p, event)
            "cancelled" -> Unit
            else -> {
                val now = System.currentTimeMillis()
                if (status != lastStatus || now - lastNotifyAt >= NOTIFY_INTERVAL_MS) {
                    lastNotifyAt = now
                    notifySafely(NOTIFICATION_PROGRESS, buildProgressNotification(p.baseName, event))
                }
            }
        }
        lastStatus = status
    }

    private fun buildProgressNotification(title: String, event: Map<String, Any?>?): android.app.Notification {
        val status = event?.get("status") as? String
        val progress = (event?.get("progress") as? Number)?.toInt() ?: 0
        val text = when (status) {
            "downloading" -> listOfNotNull(
                "$progress%",
                event["speed"] as? String,
                (event["eta"] as? String)?.let { "$it restantes" },
            ).joinToString(" · ")
            null -> "Preparando descarga…"
            else -> event["step"] as? String ?: "Procesando…"
        }
        val cancelIntent = PendingIntent.getService(
            this, 1,
            Intent(this, DownloadService::class.java).setAction(ACTION_CANCEL),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return NotificationCompat.Builder(this, CHANNEL_PROGRESS)
            .setSmallIcon(R.drawable.ic_stat_notify)
            .setContentTitle(title)
            .setContentText(text)
            .setProgress(100, progress, status != "downloading" || progress <= 0)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setContentIntent(openAppIntent())
            .addAction(0, "Cancelar", cancelIntent)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .build()
    }

    private fun showResultNotification(p: Params, event: Map<String, Any?>) {
        val builder = NotificationCompat.Builder(this, CHANNEL_RESULT)
            .setSmallIcon(R.drawable.ic_stat_notify)
        if (event["status"] == "completed") {
            builder.setContentTitle("¡Descarga completada!").setContentText(p.baseName)
        } else {
            val error = (event["error"] as? String)?.lineSequence()?.firstOrNull { it.isNotBlank() } ?: "Error desconocido"
            builder.setContentTitle("Descarga fallida")
                .setContentText(error)
                .setStyle(NotificationCompat.BigTextStyle().bigText(error))
        }
        val notification = builder
            .setAutoCancel(true)
            .setContentIntent(openAppIntent())
            .build()
        notifySafely(NOTIFICATION_RESULT, notification)
    }

    private fun openAppIntent(): PendingIntent = PendingIntent.getActivity(
        this, 0,
        Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    @SuppressLint("MissingPermission")
    private fun notifySafely(id: Int, notification: android.app.Notification) {
        val granted = Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        if (granted) NotificationManagerCompat.from(this).notify(id, notification)
    }

    private fun createChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL_PROGRESS, "Descargas en curso", NotificationManager.IMPORTANCE_LOW)
        )
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL_RESULT, "Descargas finalizadas", NotificationManager.IMPORTANCE_DEFAULT)
        )
    }

    private fun acquireWakeLock() {
        val pm = getSystemService(PowerManager::class.java)
        wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "Argos:download").apply {
            setReferenceCounted(false)
            acquire(WAKE_LOCK_TIMEOUT_MS)
        }
    }

    private fun releaseWakeLock() {
        wakeLock?.takeIf { it.isHeld }?.release()
        wakeLock = null
    }
}
