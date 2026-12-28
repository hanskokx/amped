package com.ampedplayer.amped_home_widget

import android.content.Context
import java.io.File
import org.json.JSONException
import org.json.JSONObject

/** What the app last told its home widgets, as `HomeWidgetSnapshot` writes it. */
data class HomeWidgetSnapshot(
    val state: String,
    val title: String,
    val artist: String,
    val cover: String?,
    val backdrop: String?,
    val amped: Boolean,
    val background: Int,
    val text: Int,
    val accent: Int,
    val onBackdrop: Int,
) {
    companion object {
        /** The saved snapshot, or null when there is none to read. */
        fun read(context: Context): HomeWidgetSnapshot? {
            val file = File(context.filesDir, "home_widget/snapshot.json")
            return try {
                val json = JSONObject(file.readText())
                if (json.getInt("version") != 1) return null
                val colors = json.getJSONObject("colors")
                HomeWidgetSnapshot(
                    state = json.getString("state"),
                    title = json.getString("title"),
                    artist = json.getString("artist"),
                    cover = json.path("cover"),
                    backdrop = json.path("backdrop"),
                    amped = json.getString("style") == "amped",
                    // Written as unsigned numbers.
                    background = colors.getLong("background").toInt(),
                    text = colors.getLong("text").toInt(),
                    accent = colors.getLong("accent").toInt(),
                    onBackdrop = colors.getLong("onBackdrop").toInt(),
                )
            } catch (error: java.io.IOException) {
                null
            } catch (error: JSONException) {
                null
            }
        }

        private fun JSONObject.path(key: String): String? =
            if (isNull(key)) null else getString(key)
    }
}
