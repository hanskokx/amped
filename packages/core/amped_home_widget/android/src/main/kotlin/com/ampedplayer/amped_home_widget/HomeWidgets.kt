package com.ampedplayer.amped_home_widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.BitmapFactory
import android.net.Uri
import android.view.View
import android.widget.RemoteViews

/** Draws the home widgets from the saved snapshot. */
object HomeWidgets {
    private val widgets = listOf(
        ArtworkWidget::class.java,
        ControlsWidget::class.java,
        PlayerWidget::class.java,
    )

    /** Redraws every home widget there is on the home screen. */
    fun render(context: Context) {
        val manager = AppWidgetManager.getInstance(context) ?: return
        val snapshot = HomeWidgetSnapshot.read(context)
        for (widget in widgets) {
            val ids = manager.getAppWidgetIds(ComponentName(context, widget))
            if (ids.isEmpty()) continue
            val views = when (widget) {
                ControlsWidget::class.java -> controls(context, snapshot)
                PlayerWidget::class.java -> player(context, snapshot)
                else -> artwork(context, snapshot)
            }
            manager.updateAppWidget(ids, views)
        }
    }

    /** Opens Amped. */
    fun openApp(context: Context): PendingIntent {
        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)!!
        return PendingIntent.getActivity(context, 0, launch, FLAGS)
    }

    /** Sends [command] to the player, starting Amped if it has to. */
    fun command(context: Context, command: String): PendingIntent {
        val intent = Intent(context, WidgetCommandActivity::class.java)
            // Tells the buttons' intents apart.
            .setData(Uri.parse("amped-widget:$command"))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return PendingIntent.getActivity(context, 0, intent, FLAGS)
    }

    /** With no player running, nothing is playing whatever was last written. */
    fun shownState(snapshot: HomeWidgetSnapshot?): String {
        val state = snapshot?.state ?: "stopped"
        return if (state == "playing" && AmpedHomeWidgetPlugin.live == null) "paused" else state
    }

    /** Puts the picture at [path] in the view [id], or the app's icon. */
    fun picture(context: Context, views: RemoteViews, id: Int, path: String?) {
        val bitmap = path?.let { BitmapFactory.decodeFile(it) }
        if (bitmap != null) {
            views.setImageViewBitmap(id, bitmap)
        } else {
            views.setImageViewResource(id, context.applicationInfo.icon)
        }
    }

    private fun artwork(context: Context, snapshot: HomeWidgetSnapshot?): RemoteViews =
        RemoteViews(context.packageName, R.layout.widget_artwork).apply {
            picture(context, this, R.id.widget_cover, snapshot?.cover)
            setOnClickPendingIntent(R.id.widget_cover, openApp(context))
        }

    private fun controls(context: Context, snapshot: HomeWidgetSnapshot?): RemoteViews =
        skinned(context, snapshot, cover = null) ?: RemoteViews(context.packageName, R.layout.widget_controls).apply {
            picture(context, this, R.id.widget_backdrop, snapshot?.backdrop)
            track(context, this, snapshot)
            // Over the darkened cover, in either style.
            val accent =
                if (snapshot?.amped == true) snapshot.onBackdrop else Color.WHITE
            tint(this, R.id.widget_previous, Color.WHITE)
            tint(this, R.id.widget_next, Color.WHITE)
            // Tinted glass, and a white icon that reads on the dark behind it.
            tint(this, R.id.widget_play_frame, accent)
            tint(this, R.id.widget_play, Color.WHITE)
        }

    private fun player(context: Context, snapshot: HomeWidgetSnapshot?): RemoteViews {
        skinned(context, snapshot, snapshot?.cover)?.let { return it }
        val amped = snapshot?.takeIf { it.amped }
        val layout =
            if (amped != null) R.layout.widget_player_amped else R.layout.widget_player
        return RemoteViews(context.packageName, layout).apply {
            picture(context, this, R.id.widget_cover, snapshot?.cover)
            track(context, this, snapshot)
            // The system's colors are the layout's own.
            if (amped == null) return@apply
            tint(this, R.id.widget_surface, amped.background)
            setTextColor(R.id.widget_title, amped.text)
            setTextColor(R.id.widget_artist, amped.text)
            for (id in listOf(R.id.widget_previous, R.id.widget_next)) {
                tint(this, id, amped.accent)
            }
            // Their shapes are see-through, which tinting keeps.
            for (id in listOf(R.id.widget_previous_frame, R.id.widget_next_frame)) {
                tint(this, id, amped.text)
            }
            tint(this, R.id.widget_play_frame, amped.accent)
            tint(this, R.id.widget_play, amped.text)
        }
    }

    /**
     * The widget as the skin's main window, with the [cover] in its left
     * display, or null when the snapshot has no window to show.
     */
    private fun skinned(
        context: Context,
        snapshot: HomeWidgetSnapshot?,
        cover: String?,
    ): RemoteViews? {
        if (snapshot == null) return null
        fun piece(name: String) = snapshot.skin[name]?.let { BitmapFactory.decodeFile(it) }
        // With its window for the cover, where one is wanted and can be framed.
        val docked = if (cover != null) piece("player") else null
        val window = docked ?: piece("window") ?: return null
        val layout = if (docked != null) R.layout.widget_skin_art else R.layout.widget_skin
        return RemoteViews(context.packageName, layout).apply {
            setImageViewBitmap(R.id.widget_window, window)
            setContentDescription(
                R.id.widget_window,
                listOf(snapshot.title, snapshot.artist)
                    .filter { it.isNotEmpty() }
                    .joinToString()
                    .ifEmpty { context.getString(R.string.home_widget_nothing) },
            )
            piece("state_" + shownState(snapshot))?.let {
                setImageViewBitmap(R.id.widget_state, it)
            }
            if (docked != null) picture(context, this, R.id.widget_cover, cover)
            setOnClickPendingIntent(android.R.id.background, openApp(context))
            for ((id, command) in listOf(
                R.id.widget_previous to "previous",
                R.id.widget_play to "play",
                R.id.widget_pause to "togglePlayPause",
                R.id.widget_stop to "stop",
                R.id.widget_next to "next",
            )) {
                setOnClickPendingIntent(id, command(context, command))
            }
        }
    }

    /** The title, the artist and the buttons, and what a tap elsewhere does. */
    private fun track(context: Context, views: RemoteViews, snapshot: HomeWidgetSnapshot?) {
        val title = snapshot?.title.orEmpty()
        val artist = snapshot?.artist.orEmpty()
        views.setTextViewText(
            R.id.widget_title,
            title.ifEmpty { context.getString(R.string.home_widget_nothing) },
        )
        views.setTextViewText(R.id.widget_artist, artist)
        views.setViewVisibility(
            R.id.widget_artist,
            if (artist.isEmpty()) View.GONE else View.VISIBLE,
        )
        val playing = shownState(snapshot) == "playing"
        views.setImageViewResource(
            R.id.widget_play,
            if (playing) R.drawable.ic_widget_pause else R.drawable.ic_widget_play,
        )
        views.setContentDescription(
            R.id.widget_play,
            context.getString(
                if (playing) R.string.home_widget_pause else R.string.home_widget_play,
            ),
        )
        views.setOnClickPendingIntent(android.R.id.background, openApp(context))
        views.setOnClickPendingIntent(R.id.widget_previous, command(context, "previous"))
        views.setOnClickPendingIntent(R.id.widget_play, command(context, "togglePlayPause"))
        views.setOnClickPendingIntent(R.id.widget_next, command(context, "next"))
    }

    private fun tint(views: RemoteViews, id: Int, color: Int) {
        views.setInt(id, "setColorFilter", color)
    }

    private const val FLAGS =
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
}
