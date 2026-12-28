package io.github.jesusc1755.argos.update

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.content.pm.PackageInfoCompat
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext
import java.io.File
import java.io.IOException
import java.net.URL
import java.security.MessageDigest
import javax.net.ssl.HttpsURLConnection

/**
 * Descarga el APK de una actualización y lanza el instalador del sistema. Antes de instalar
 * comprueba que sea Argos y que esté firmado con la misma clave que la app instalada: con otra
 * clave Android rechazaría la actualización con un error poco claro.
 */
class UpdateInstaller(private val activity: Activity) {
    private val packageManager get() = activity.packageManager
    private val folder get() = File(activity.cacheDir, "updates")
    private val apk get() = File(folder, "argos-update.apk")
    private var installing = false

    fun installedVersion(): String = packageManager.getPackageInfo(activity.packageName, 0).versionName.orEmpty()

    /** Prepara en segundo plano el APK de Argos y vuelve al hilo principal para abrir el instalador. */
    suspend fun install(tag: String, version: String, name: String, sha256: String, onProgress: (Int) -> Unit): String {
        if (installing) throw IOException("Ya se está preparando una actualización.")
        if (!versionPattern.matches(version) || tag.removePrefix("v") != version ||
            !apkPattern.matches(name) || !name.startsWith("Argos-$version-") || !sha256Pattern.matches(sha256)
        ) {
            throw IOException("Los datos de la actualización no son válidos.")
        }
        val url = GitHubReleases.assetUrl(tag, name)
        installing = true
        try {
            withContext(Dispatchers.IO) { prepare(url, version, sha256, onProgress) }
            return openInstaller()
        } finally {
            installing = false
        }
    }

    private suspend fun prepare(url: String, version: String, expectedHash: String, onProgress: (Int) -> Unit) {
        if (!folder.mkdirs() && !folder.isDirectory) throw IOException("No se pudo preparar la caché del APK.")
        if (apk.isFile && checksum(apk).equals(expectedHash, ignoreCase = true)) {
            verifyPackage(apk, version)
            return
        }

        val partial = File(folder, "argos-update.part.apk")
        try {
            val actual = download(url, partial, onProgress)
            if (!actual.equals(expectedHash, ignoreCase = true)) {
                throw IOException("La descarga está dañada (la suma SHA-256 no coincide).")
            }
            verifyPackage(partial, version)
            if (!partial.renameTo(apk)) throw IOException("No se pudo guardar la actualización.")
        } finally {
            partial.delete()
        }
    }

    private suspend fun download(url: String, partial: File, onProgress: (Int) -> Unit): String {
        val digest = MessageDigest.getInstance("SHA-256")
        val connection = URL(url).openConnection() as HttpsURLConnection
        try {
            connection.connectTimeout = 10_000
            connection.readTimeout = 20_000
            connection.setRequestProperty("User-Agent", "Argos")
            if (connection.responseCode != HttpsURLConnection.HTTP_OK) throw IOException("HTTP ${connection.responseCode} al descargar")
            val total = connection.contentLengthLong
            var done = 0L
            var lastPercent = -1
            connection.inputStream.use { input ->
                partial.outputStream().use { output ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        currentCoroutineContext().ensureActive()
                        val read = input.read(buffer)
                        if (read < 0) break
                        output.write(buffer, 0, read)
                        digest.update(buffer, 0, read)
                        done += read
                        val percent = if (total > 0) (done * 100 / total).toInt().coerceAtMost(100) else 0
                        if (percent != lastPercent) {
                            lastPercent = percent
                            withContext(Dispatchers.Main) { onProgress(percent) }
                        }
                    }
                }
            }
            return digest.digest().toHex()
        } finally {
            connection.disconnect()
        }
    }

    private suspend fun checksum(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                currentCoroutineContext().ensureActive()
                val read = input.read(buffer)
                if (read < 0) break
                digest.update(buffer, 0, read)
            }
        }
        return digest.digest().toHex()
    }

    private fun ByteArray.toHex() = joinToString("") { "%02x".format(it) }

    /**
     * Abre el instalador del sistema con el APK descargado. Devuelve `needsPermission` si Argos aún
     * no puede instalar apps: abre esa pantalla de ajustes y el APK se conserva para reintentar.
     */
    private fun openInstaller(): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
            activity.startActivity(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${activity.packageName}"))
            )
            return NEEDS_PERMISSION
        }
        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.updates", apk)
        activity.startActivity(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        )
        return STARTED
    }

    private fun verifyPackage(file: File, expectedVersion: String) {
        val archive = packageManager.getPackageArchiveInfo(file.path, signatureFlag())
            ?: throw IOException("El archivo descargado no es un APK válido")
        if (archive.packageName != activity.packageName) throw IOException("El archivo descargado no es de Argos")
        val installed = packageManager.getPackageInfo(activity.packageName, signatureFlag())
        val installedSigners = signersOf(installed)
        if (installedSigners.isEmpty() || signersOf(archive) != installedSigners) {
            throw IOException("El APK tiene una firma distinta a la aplicación instalada.")
        }
        if (archive.versionName != expectedVersion ||
            PackageInfoCompat.getLongVersionCode(archive) <= PackageInfoCompat.getLongVersionCode(installed)
        ) {
            throw IOException("El APK no corresponde a una versión posterior de Argos.")
        }
    }

    private fun signatureFlag(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) PackageManager.GET_SIGNING_CERTIFICATES else signaturesFlag()

    @Suppress("DEPRECATION")
    @SuppressLint("PackageManagerGetSignatures")
    private fun signaturesFlag(): Int = PackageManager.GET_SIGNATURES

    @Suppress("DEPRECATION")
    private fun signersOf(info: PackageInfo) =
        (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.signingInfo?.apkContentsSigners else info.signatures)
            ?.toSet().orEmpty()

    companion object {
        const val STARTED = "started"
        const val NEEDS_PERMISSION = "needsPermission"
        private val versionPattern = Regex("""[0-9]+\.[0-9]+\.[0-9]+""")
        private val apkPattern = Regex("""Argos-[0-9]+\.[0-9]+\.[0-9]+-Android-(arm64|arm64-v8a|armeabi-v7a|x86|x86_64|universal)\.apk""")
        private val sha256Pattern = Regex("[0-9a-fA-F]{64}")
    }
}
