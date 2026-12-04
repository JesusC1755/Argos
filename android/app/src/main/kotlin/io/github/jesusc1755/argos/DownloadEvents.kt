package io.github.jesusc1755.argos

import java.util.Locale

/** Eventos de progreso que se envían a Flutter (ver `AndroidNativeEngine._toProgress`). */
object DownloadEvents {

    fun downloading(progress: Double, speed: String?, etaSeconds: Long) = mapOf(
        "status" to "downloading",
        "progress" to progress.coerceIn(0.0, 100.0),
        "speed" to speed,
        "eta" to formatEta(etaSeconds),
        "step" to "Descargando flujo de medios…",
    )

    fun processing(step: String) = mapOf(
        "status" to "processing",
        "progress" to 99.0,
        "step" to step,
    )

    /** Velocidad legible (`8.52MiB/s`); null si aún no hay medida. */
    fun formatSpeed(bytesPerSecond: Double): String? = when {
        bytesPerSecond <= 0 -> null
        bytesPerSecond >= 1024 * 1024 -> "%.2fMiB/s".format(Locale.US, bytesPerSecond / (1024 * 1024))
        else -> "%.2fKiB/s".format(Locale.US, bytesPerSecond / 1024)
    }

    /** Quita las líneas vacías de un mensaje de error para mostrarlo en la UI. */
    fun cleanError(message: String?): String {
        val cleaned = message
            ?.lines()
            ?.filterNot { it.isBlank() }
            ?.joinToString("\n")
            ?.trim()
        return if (cleaned.isNullOrEmpty()) "Error desconocido durante la operación" else cleaned
    }

    private fun formatEta(seconds: Long): String? {
        if (seconds < 0) return null
        val h = seconds / 3600
        val m = (seconds % 3600) / 60
        val s = seconds % 60
        return if (h > 0) "%d:%02d:%02d".format(h, m, s) else "%02d:%02d".format(m, s)
    }
}
