package com.ampedplayer.amped_home_widget

import android.content.Context
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** The app's side of the home widgets: redraws them, and takes their commands. */
class AmpedHomeWidgetPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null
    private var context: Context? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "amped/home_widget").also {
            it.setMethodCallHandler(this)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        if (live != null && live === channel) {
            live = null
            HomeWidgets.render(binding.applicationContext)
        }
        channel = null
        context = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "update" -> {
                context?.let { HomeWidgets.render(it) }
                result.success(null)
            }
            // Only the engine with the player says this. The background
            // refresh runs another, which must never be sent a command.
            "ready" -> {
                live = channel
                result.success(pending)
                pending = null
                context?.let { HomeWidgets.render(it) }
            }
            else -> result.notImplemented()
        }
    }

    companion object {
        /** The channel to the player, while there is one. */
        var live: MethodChannel? = null
            private set

        /** A command waiting for the player to start. */
        var pending: String? = null
    }
}
