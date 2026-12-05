package io.github.jesusc1755.argos.playback

import android.app.PendingIntent
import android.content.Intent
import androidx.annotation.OptIn
import androidx.media3.common.util.UnstableApi
import androidx.media3.session.DefaultMediaNotificationProvider
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService
import io.github.jesusc1755.argos.R

/**
 * Expone el reproductor como sesión multimedia: Media3 muestra la notificación con los controles
 * (también en la pantalla de bloqueo) y mantiene el servicio en primer plano mientras suena, para
 * que el sistema no corte el audio con la app en segundo plano. El reproductor es el de
 * [PlaybackEngine], que arranca y detiene este servicio.
 */
@OptIn(UnstableApi::class)
class PlaybackService : MediaSessionService() {
    private var session: MediaSession? = null

    override fun onCreate() {
        super.onCreate()
        val openApp = PendingIntent.getActivity(
            this,
            0,
            packageManager.getLaunchIntentForPackage(packageName)?.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        session = MediaSession.Builder(this, PlaybackEngine.get(this).player).setSessionActivity(openApp).build()
        setMediaNotificationProvider(DefaultMediaNotificationProvider(this).apply { setSmallIcon(R.drawable.ic_stat_notify) })
    }

    override fun onGetSession(controllerInfo: MediaSession.ControllerInfo): MediaSession? = session

    /** Al barrer la app de recientes la interfaz de Flutter desaparece: se detiene todo. */
    override fun onTaskRemoved(rootIntent: Intent?) {
        PlaybackEngine.get(this).stop()
        stopSelf()
    }

    /** Solo se libera la sesión: el reproductor es del motor y sigue vivo. */
    override fun onDestroy() {
        session?.release()
        session = null
        super.onDestroy()
    }
}
