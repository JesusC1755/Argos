package io.github.jesusc1755.argos

import org.json.JSONObject

/**
 * Consultas de YouTube sin cuenta que usan el cliente WEB: búsqueda, videos de un canal y datos
 * de la pantalla de un video.
 * Devuelven el JSON crudo; los parsers de Dart lo interpretan. El cliente IOS (el del extractor)
 * no devuelve resultados de búsqueda ni de canales.
 *
 * Si YouTube rechaza la versión, actualizar `YouTubeClients.Web` (ver ese archivo).
 */
object YouTubeWeb {

    /** Valor de `params` que pide la pestaña "Videos" de un canal (sin Shorts ni directos). */
    private const val CHANNEL_VIDEOS_TAB = "EgZ2aWRlb3PyBgQKAjoA"

    /** Primera página de resultados de [query]. */
    fun search(query: String): String = post("search", JSONObject().put("query", query))

    /** Siguiente página de una búsqueda, con el token que devolvió la anterior. */
    fun searchMore(token: String): String = post("search", JSONObject().put("continuation", token))

    /** Datos de la pantalla del video [videoId]: su canal, entre otros. */
    fun watchNext(videoId: String): String = post("next", JSONObject().put("videoId", videoId))

    /** Siguiente página de videos relacionados, con el token que devolvió la anterior. */
    fun watchMore(token: String): String = post("next", JSONObject().put("continuation", token))

    /** Cabecera y primera página de videos del canal [channelId]. */
    fun channelVideos(channelId: String): String =
        post("browse", JSONObject().put("browseId", channelId).put("params", CHANNEL_VIDEOS_TAB))

    /** Siguiente página de videos de un canal, con el token que devolvió la anterior. */
    fun channelMore(token: String): String = post("browse", JSONObject().put("continuation", token))

    private fun post(endpoint: String, body: JSONObject): String {
        val client = JSONObject()
            .put("clientName", YouTubeClients.Web.NAME)
            .put("clientVersion", YouTubeClients.Web.VERSION)
            .put("hl", "es")
            .put("gl", "CO")
        body.put("context", JSONObject().put("client", client))
        return YouTubeApi.post(endpoint, body, YouTubeClients.Web.ID, YouTubeClients.Web.VERSION, YouTubeClients.Web.USER_AGENT).toString()
    }
}
