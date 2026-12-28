package com.ampedplayer.amped_home_widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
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
        skinned(context, snapshot, R.layout.widget_controls_skin) ?: RemoteViews(context.packageName, R.layout.widget_controls).apply {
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
        skinned(context, snapshot, R.layout.widget_player_skin)?.let { views ->
            picture(context, views, R.id.widget_cover, snapshot?.cover)
            return views
        }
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
     * The widget in the skin's own pictures, or null when the snapshot has
     * none or not all of them can be read.
     */
    private fun skinned(
        context: Context,
        snapshot: HomeWidgetSnapshot?,
        layout: Int,
    ): RemoteViews? {
        if (snapshot == null) return null
        fun piece(name: String) = snapshot.skin[name]?.let { BitmapFactory.decodeFile(it) }
        val panel = piece("panel") ?: return null
        val track = piece("track") ?: return null
        val playing = shownState(snapshot) == "playing"
        val play = piece(if (playing) "pause" else "play") ?: return null
        val previous = piece("previous") ?: return null
        val next = piece("next") ?: return null
        return RemoteViews(context.packageName, layout).apply {
            // The panel's edge, in its pictures' pixels.
            val edge = 12
            val xs = listOf(0, edge, panel.width - edge, panel.width)
            val ys = listOf(0, edge, panel.height - edge, panel.height)
            val ids = listOf(
                R.id.widget_panel_0, R.id.widget_panel_1, R.id.widget_panel_2,
                R.id.widget_panel_3, R.id.widget_panel_4, R.id.widget_panel_5,
                R.id.widget_panel_6, R.id.widget_panel_7, R.id.widget_panel_8,
            )
            for ((i, id) in ids.withIndex()) {
                val x = xs[i % 3]
                val y = ys[i / 3]
                setImageViewBitmap(
                    id,
                    Bitmap.createBitmap(panel, x, y, xs[i % 3 + 1] - x, ys[i / 3 + 1] - y),
                )
            }
            setImageViewBitmap(R.id.widget_track, track)
            setContentDescription(
                R.id.widget_track,
                listOf(snapshot.title, snapshot.artist)
                    .filter { it.isNotEmpty() }
                    .joinToString()
                    .ifEmpty { context.getString(R.string.home_widget_nothing) },
            )
            setImageViewBitmap(R.id.widget_previous, previous)
            setImageViewBitmap(R.id.widget_play, play)
            setImageViewBitmap(R.id.widget_next, next)
            setContentDescription(
                R.id.widget_play,
                context.getString(
                    if (playing) R.string.home_widget_pause else R.string.home_widget_play,
                ),
            )
            buttons(context, this)
        }
    }

    /** What a tap on each button and elsewhere does. */
    private fun buttons(context: Context, views: RemoteViews) {
        views.setOnClickPendingIntent(android.R.id.background, openApp(context))
        views.setOnClickPendingIntent(R.id.widget_previous, command(context, "previous"))
        views.setOnClickPendingIntent(R.id.widget_play, command(context, "togglePlayPause"))
        views.setOnClickPendingIntent(R.id.widget_next, command(context, "next"))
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
        buttons(context, views)
    }

    private fun tint(views: RemoteViews, id: Int, color: Int) {
        views.setInt(id, "setColorFilter", color)
    }

    private const val FLAGS =
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
}
