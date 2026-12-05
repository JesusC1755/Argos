package io.github.jesusc1755.argos.playback

import android.net.Uri
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import androidx.media3.datasource.TransferListener
import java.io.EOFException

/**
 * Lee una URL de YouTube en bloques `Range` de 10 MB. Con un rango abierto (lo que pide ExoPlayer
 * por defecto) YouTube limita la velocidad a ~0,7 MB/s; por bloques llega a ~15 MB/s, igual que
 * `DirectDownloader`. [totalLength] es el tamaño del archivo (`contentLength` del formato); si no
 * se conoce, se delega la petición tal cual.
 */
@OptIn(UnstableApi::class)
class ChunkedHttpDataSource(
    private val upstream: DataSource,
    private val totalLength: Long,
) : DataSource {
    private var spec: DataSpec? = null
    private var passthrough = false
    private var position = 0L
    private var end = 0L
    private var chunkEnd = 0L
    private var chunkOpen = false

    override fun addTransferListener(transferListener: TransferListener) {
        upstream.addTransferListener(transferListener)
    }

    override fun open(dataSpec: DataSpec): Long {
        spec = dataSpec
        val bounded = dataSpec.length != C.LENGTH_UNSET.toLong()
        if (!bounded && totalLength <= 0) {
            passthrough = true
            return upstream.open(dataSpec)
        }
        passthrough = false
        position = dataSpec.position
        end = if (bounded) position + dataSpec.length else totalLength
        openChunk()
        return end - position
    }

    override fun read(buffer: ByteArray, offset: Int, length: Int): Int {
        if (passthrough) return upstream.read(buffer, offset, length)
        if (length == 0) return 0
        if (position >= end) return C.RESULT_END_OF_INPUT
        if (position >= chunkEnd) {
            upstream.close()
            chunkOpen = false
            openChunk()
        }
        val wanted = minOf(length.toLong(), chunkEnd - position).toInt()
        val read = upstream.read(buffer, offset, wanted)
        // El servidor cerró el bloque antes de tiempo: ExoPlayer reintenta desde donde iba.
        if (read == C.RESULT_END_OF_INPUT) throw EOFException("Bloque cerrado en $position de $chunkEnd")
        position += read
        return read
    }

    override fun getUri(): Uri? = upstream.uri

    override fun getResponseHeaders(): Map<String, List<String>> = upstream.responseHeaders

    override fun close() {
        if (passthrough || chunkOpen) upstream.close()
        chunkOpen = false
        passthrough = false
    }

    private fun openChunk() {
        val length = minOf(CHUNK_SIZE, end - position)
        upstream.open(spec!!.buildUpon().setPosition(position).setLength(length).build())
        chunkEnd = position + length
        chunkOpen = true
    }

    private companion object {
        const val CHUNK_SIZE = 10L * 1024 * 1024
    }
}
