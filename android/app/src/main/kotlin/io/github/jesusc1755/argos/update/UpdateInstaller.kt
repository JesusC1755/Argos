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
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest

/**
 * Descarga el APK de una actualización y lanza el instalador del sistema. Antes de instalar
 * comprueba que sea Argos y que esté firmado con la misma clave que la app instalada: con otra
 * clave Android rechazaría la actualización con un error poco claro.
 */
class UpdateInstaller(private val activity: Activity) {
    private val packageManager get() = activity.packageManager
    private val folder get() = File(activity.cacheDir, "updates")
    private val apk get() = File(folder, "argos-update.apk")

    fun installedVersion(): String = packageManager.getPackageInfo(activity.packageName, 0).versionName.orEmpty()

    /** Baja [url] a la caché. [onProgress] recibe el porcentaje (0–100) cada vez que cambia. */
    fun download(url: String, sha256: String?, onProgress: (Int) -> Unit) {
        folder.mkdirs()
        apk.delete()
        val partial = File(folder, "argos-update.apk.part")
        val digest = MessageDigest.getInstance("SHA-256")
        val connection = URL(url).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 10_000
            connection.readTimeout = 20_000
            if (connection.responseCode != HttpURLConnection.HTTP_OK) throw IOException("HTTP ${connection.responseCode} al descargar")
            val total = connection.contentLengthLong
            var done = 0L
            var lastPercent = -1
            connection.inputStream.use { input ->
                partial.outputStream().use { output ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) break
                        output.write(buffer, 0, read)
                        digest.update(buffer, 0, read)
                        done += read
                        val percent = if (total > 0) (done * 100 / total).toInt() else 0
                        if (percent != lastPercent) {
                            lastPercent = percent
                            onProgress(percent)
                        }
                    }
                }
            }
        } catch (e: Exception) {
            partial.delete()
            throw e
        } finally {
            connection.disconnect()
        }

        val actual = digest.digest().joinToString("") { "%02x".format(it) }
        if (sha256 != null && !actual.equals(sha256, ignoreCase = true)) {
            partial.delete()
            throw IOException("La descarga está dañada (la suma SHA-256 no coincide)")
        }
        if (!partial.renameTo(apk)) throw IOException("No se pudo guardar la actualización")
    }

    /**
     * Abre el instalador del sistema con el APK descargado. Devuelve `needsPermission` si Argos aún
     * no puede instalar apps: abre esa pantalla de ajustes y el APK se conserva para reintentar.
     */
    fun install(): String {
        if (!apk.exists()) throw IOException("No hay ninguna actualización descargada")
        checkSameSigner()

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

    private fun checkSameSigner() {
        val archive = packageInfo(apk.path)
            ?: throw IOException("El archivo descargado no es un APK válido")
        if (archive.packageName != activity.packageName) throw IOException("El archivo descargado no es de Argos")
        val installed = packageManager.getPackageInfo(activity.packageName, signatureFlag())
        if (signersOf(archive) != signersOf(installed)) {
            throw IOException("La actualización está firmada con otra clave: desinstala Argos e instala la nueva versión a mano")
        }
    }

    private fun packageInfo(path: String): PackageInfo? = packageManager.getPackageArchiveInfo(path, signatureFlag())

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
    }
}
