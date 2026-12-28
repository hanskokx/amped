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

    private fun artwork(context: Context, snapshot: HomeWidgetSnapshot?): RemoteViews {
        // In the skin's window where the snapshot has one.
        val window = snapshot?.skin?.get("art")?.let { BitmapFactory.decodeFile(it) }
        val layout =
            if (window != null) R.layout.widget_artwork_skin else R.layout.widget_artwork
        return RemoteViews(context.packageName, layout).apply {
            if (window != null) setImageViewBitmap(R.id.widget_window, window)
            picture(context, this, R.id.widget_cover, snapshot?.cover)
            setOnClickPendingIntent(android.R.id.background, openApp(context))
            setOnClickPendingIntent(R.id.widget_cover, openApp(context))
        }
    }

    private fun controls(context: Context, snapshot: HomeWidgetSnapshot?): RemoteViews =
        overCover(context, snapshot, R.layout.widget_controls)

    private fun player(context: Context, snapshot: HomeWidgetSnapshot?): RemoteViews =
        overCover(context, snapshot, R.layout.widget_player).apply {
            picture(context, this, R.id.widget_cover, snapshot?.cover)
        }

    /** The track and its buttons over the blurred cover, which is darkened. */
    private fun overCover(
        context: Context,
        snapshot: HomeWidgetSnapshot?,
        layout: Int,
    ): RemoteViews =
        RemoteViews(context.packageName, layout).apply {
            picture(context, this, R.id.widget_backdrop, snapshot?.backdrop)
            track(context, this, snapshot)
            tint(this, R.id.widget_previous, Color.WHITE)
            tint(this, R.id.widget_next, Color.WHITE)
            // Tinted glass, and a white icon that reads on the dark behind it.
            // The System style's tint is the layout's own.
            if (snapshot?.amped == true) {
                tint(this, R.id.widget_play_frame, snapshot.onBackdrop)
            }
            tint(this, R.id.widget_play, Color.WHITE)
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
