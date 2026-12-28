package com.ampedplayer.amped_home_widget

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Where a home widget's buttons lead. A running player is told; otherwise
 * Amped is opened and told once it has started. An activity, as only one may
 * open the app from here.
 */
class WidgetCommandActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val command = intent?.data?.schemeSpecificPart
        if (command != null) pass(command)
        finish()
    }

    private fun pass(command: String) {
        val live = AmpedHomeWidgetPlugin.live
        if (live != null) {
            live.invokeMethod("command", command)
            // With no track there is nothing to play, so show the app.
            if (HomeWidgetSnapshot.read(this)?.title.isNullOrEmpty()) open()
            return
        }
        // The button showed Play, so that is what was meant.
        AmpedHomeWidgetPlugin.pending =
            if (command == "togglePlayPause") "play" else command
        open()
    }

    private fun open() {
        packageManager.getLaunchIntentForPackage(packageName)?.let {
            startActivity(it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
    }
}
