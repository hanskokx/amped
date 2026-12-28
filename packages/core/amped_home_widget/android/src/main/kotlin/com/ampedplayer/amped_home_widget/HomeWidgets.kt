package com.ampedplayer.amped_home_widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.net.Uri
import android.widget.RemoteViews

/** Draws the home widgets from the saved snapshot. */
object HomeWidgets {
    private val widgets = listOf(ArtworkWidget::class.java)

    /** Redraws every home widget there is on the home screen. */
    fun render(context: Context) {
        val manager = AppWidgetManager.getInstance(context) ?: return
        val snapshot = HomeWidgetSnapshot.read(context)
        for (widget in widgets) {
            val ids = manager.getAppWidgetIds(ComponentName(context, widget))
            if (ids.isEmpty()) continue
            val views = when (widget) {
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

    private const val FLAGS =
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
}
