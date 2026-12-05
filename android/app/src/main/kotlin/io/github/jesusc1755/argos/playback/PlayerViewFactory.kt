package io.github.jesusc1755.argos.playback

import android.content.Context
import android.view.TextureView
import android.view.View
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

/**
 * Vista de Flutter (`AndroidView`) donde se dibuja el video de [PlaybackEngine]. Los parámetros de
 * creación pueden traer `keepScreenOn` (por defecto verdadero) para no apagar la pantalla.
 */
class PlayerViewFactory(private val engine: () -> PlaybackEngine) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val engine = engine()
        val keepScreenOn = (args as? Map<*, *>)?.get("keepScreenOn") as? Boolean ?: true
        val texture = TextureView(context).apply { this.keepScreenOn = keepScreenOn }
        engine.attach(texture)
        return object : PlatformView {
            override fun getView(): View = texture

            override fun dispose() = engine.detach(texture)
        }
    }

    companion object {
        const val VIEW_TYPE = "io.github.jesusc1755.argos/player_view"
    }
}
