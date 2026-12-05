package io.github.jesusc1755.argos

import org.json.JSONObject

/**
 * Búsqueda de YouTube sin cuenta: `/youtubei/v1/search` con el cliente WEB. Devuelve el JSON
 * crudo; `SearchResultParser` (Dart) lo interpreta. El cliente IOS no devuelve resultados.
 *
 * Si YouTube rechaza la versión, actualizar [CLIENT_VERSION] con la de una petición real del
 * navegador a `youtubei/v1/search` (`context.client.clientVersion`).
 */
object YouTubeSearch {
    private const val CLIENT_ID = "1"
    private const val CLIENT_VERSION = "2.20251201.01.00"
    private const val USER_AGENT =
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"

    /** Primera página de resultados de [query]. */
    fun search(query: String): String = post(JSONObject().put("query", query))

    /** Siguiente página, con el token que devolvió la anterior. */
    fun continuation(token: String): String = post(JSONObject().put("continuation", token))

    private fun post(body: JSONObject): String {
        val client = JSONObject()
            .put("clientName", "WEB")
            .put("clientVersion", CLIENT_VERSION)
            .put("hl", "es")
            .put("gl", "CO")
        body.put("context", JSONObject().put("client", client))
        return YouTubeApi.post("search", body, CLIENT_ID, CLIENT_VERSION, USER_AGENT).toString()
    }
}
