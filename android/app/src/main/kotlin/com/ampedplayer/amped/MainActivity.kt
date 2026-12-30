package com.ampedplayer.amped

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.util.Log
import com.ampedplayer.amped_device.AmpedDevicePlugin
import com.ryanheise.audioservice.AudioServiceActivity
import java.io.File
import java.util.UUID

// Shares its Flutter engine with the playback service, so the player goes on
// when the activity is gone.
class MainActivity : AudioServiceActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Not again when the system makes the activity anew.
        if (savedInstanceState == null) open(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        open(intent)
    }

    /// Copies the file another app asked Amped to open, then tells Dart it
    /// is there to take.
    private fun open(intent: Intent?) {
        if (intent?.action != Intent.ACTION_VIEW) return
        // Coming back through the recent apps repeats the intent.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        val uri = intent.data ?: return
        if (uri.scheme != "content" && uri.scheme != "file") return
        val resolver = applicationContext.contentResolver
        val cache = cacheDir
        // A file in the cloud can take a while to come.
        Thread {
            try {
                val name = nameOf(uri)
                // A folder each, so that files of one name don't meet.
                val folder = File(cache, "amped_opened/${UUID.randomUUID()}")
                folder.mkdirs()
                val copy = File(folder, name)
                resolver.openInputStream(uri)!!.use { input ->
                    copy.outputStream().use { output ->
                        // A playlist or a backup is copied whole. Anything
                        // else only to a byte more than a preset may be,
                        // which is enough for Dart to turn down what is
                        // larger.
                        val buffer = ByteArray(8192)
                        var left =
                            when (name.substringAfterLast('.').lowercase()) {
                                "ampcfg" -> MAX_BACKUP_BYTES
                                in PLAYLIST_EXTENSIONS -> MAX_PLAYLIST_BYTES
                                else -> MAX_OPENED_BYTES
                            }
                        while (left > 0) {
                            val read = input.read(buffer, 0, minOf(left, buffer.size))
                            if (read < 0) break
                            output.write(buffer, 0, read)
                            left -= read
                        }
                    }
                }
                Handler(Looper.getMainLooper()).post {
                    AmpedDevicePlugin.openedFiles.add(copy.path)
                    AmpedDevicePlugin.channel?.invokeMethod("filesOpened", null)
                }
            } catch (error: Exception) {
                Log.w("Amped", "Could not open $uri", error)
            }
        }.start()
    }

    /// The name of the file at [uri], without any folders.
    private fun nameOf(uri: Uri): String {
        var name: String? = null
        if (uri.scheme == "content") {
            contentResolver
                .query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor ->
                    if (cursor.moveToFirst()) name = cursor.getString(0)
                }
        }
        val last = (name ?: uri.lastPathSegment ?: "file").substringAfterLast('/')
        return if (last.isEmpty() || last == "." || last == "..") "file" else last
    }

    private companion object {
        const val MAX_OPENED_BYTES = 64 * 1024 + 1
        const val MAX_PLAYLIST_BYTES = 8 * 1024 * 1024
        // A byte more than Dart restores, so that it can tell.
        const val MAX_BACKUP_BYTES = 512 * 1024 * 1024 + 1
        val PLAYLIST_EXTENSIONS = setOf("m3u", "m3u8", "pls")
    }
}