package io.github.jesusc1755.argos.playback

import android.content.Context
import android.view.TextureView
import android.view.View
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

/** Vista de Flutter (`AndroidView`) donde se dibuja el video de [PlaybackEngine]. */
class PlayerViewFactory(private val engine: () -> PlaybackEngine) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val engine = engine()
        // La pantalla no se apaga sola mientras se ve el video.
        val texture = TextureView(context).apply { keepScreenOn = true }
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
