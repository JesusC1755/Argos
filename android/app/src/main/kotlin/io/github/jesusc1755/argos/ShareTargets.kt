package io.github.jesusc1755.argos

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.AdaptiveIconDrawable
import android.graphics.drawable.Drawable
import android.os.Build
import java.io.ByteArrayOutputStream

/**
 * Las apps a las que se puede enviar un texto, para que Flutter dibuje su propio menú de compartir
 * (el selector del sistema no se puede cambiar de aspecto). Cada destino es una actividad concreta: su [id]
 * es el nombre del componente, que [intentFor] convierte de nuevo en el envío.
 */
object ShareTargets {
    private const val ICON_SIZE_PX = 96

    /** Lista de `id`, `label` e `icon` (PNG) de las apps que aceptan texto, sin Argos. */
    fun list(context: Context): List<Map<String, Any>> {
        val packageManager = context.packageManager
        return packageManager.queryIntentActivities(textIntent(), 0)
            .filter { it.activityInfo.packageName != context.packageName }
            .map {
                mapOf(
                    "id" to ComponentName(it.activityInfo.packageName, it.activityInfo.name).flattenToString(),
                    "label" to it.loadLabel(packageManager).toString(),
                    "icon" to png(it.loadIcon(packageManager)),
                )
            }
    }

    /** Envío de [text] directamente a la actividad [id], sin pasar por el selector del sistema. */
    fun intentFor(id: String, text: String, subject: String?): Intent? {
        val component = ComponentName.unflattenFromString(id) ?: return null
        return textIntent(text, subject).setComponent(component)
    }

    /** Selector del sistema con todas las opciones, para lo que el menú propio no muestra. */
    fun chooser(text: String, subject: String?): Intent = Intent.createChooser(textIntent(text, subject), null)

    private fun textIntent(text: String? = null, subject: String? = null): Intent {
        val intent = Intent(Intent.ACTION_SEND).setType("text/plain")
        if (text != null) intent.putExtra(Intent.EXTRA_TEXT, text)
        if (subject != null) intent.putExtra(Intent.EXTRA_SUBJECT, subject)
        return intent
    }

    /**
     * Los iconos adaptativos se dibujan sin la máscara del teléfono (sus capas ocupan 108 dp y solo
     * se ven los 72 dp centrales): Flutter los recorta en círculo, y con la máscara quedarían como
     * un cuadrado de esquinas cortadas.
     */
    private fun png(drawable: Drawable): ByteArray {
        val bitmap = Bitmap.createBitmap(ICON_SIZE_PX, ICON_SIZE_PX, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && drawable is AdaptiveIconDrawable) {
            val margin = ICON_SIZE_PX / 4
            val layers = listOfNotNull(drawable.background, drawable.foreground)
            layers.forEach {
                it.setBounds(-margin, -margin, ICON_SIZE_PX + margin, ICON_SIZE_PX + margin)
                it.draw(canvas)
            }
        } else {
            drawable.setBounds(0, 0, ICON_SIZE_PX, ICON_SIZE_PX)
            drawable.draw(canvas)
        }
        return ByteArrayOutputStream().also { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }.toByteArray()
    }
}
