package com.ampedplayer.amped

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.Log
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID

// Shares its Flutter engine with the playback service, so the player goes on
// when the activity is gone.
class MainActivity : AudioServiceActivity() {
    private var accessResult: MethodChannel.Result? = null
    private var exportResult: MethodChannel.Result? = null
    private var exportSource: File? = null

    // What reading the audio in shared storage takes.
    private val audioPermission =
        if (Build.VERSION.SDK_INT >= 33) Manifest.permission.READ_MEDIA_AUDIO
        else Manifest.permission.READ_EXTERNAL_STORAGE

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Not again when the system makes the activity anew.
        if (savedInstanceState == null) open(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        open(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val device =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "amped/device")
        channel = device
        device.setMethodCallHandler { call, result ->
                when (call.method) {
                    "audioAccess" -> audioAccess(result)
                    "takeOpenedFiles" -> {
                        result.success(openedFiles.toList())
                        openedFiles.clear()
                    }
                    "shareFile" -> shareFile(File(call.argument<String>("path")!!), result)
                    "exportFile" -> exportFile(File(call.argument<String>("path")!!), result)
                    "openSettings" -> {
                        startActivity(
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.fromParts("package", packageName, null),
                            ),
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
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
                        // A playlist is copied whole. Anything else only to
                        // a byte more than a preset may be, which is enough
                        // for Dart to turn down what is larger.
                        val buffer = ByteArray(8192)
                        val list =
                            name.substringAfterLast('.').lowercase() in PLAYLIST_EXTENSIONS
                        var left = if (list) MAX_PLAYLIST_BYTES else MAX_OPENED_BYTES
                        while (left > 0) {
                            val read = input.read(buffer, 0, minOf(left, buffer.size))
                            if (read < 0) break
                            output.write(buffer, 0, read)
                            left -= read
                        }
                    }
                }
                Handler(Looper.getMainLooper()).post {
                    openedFiles.add(copy.path)
                    channel?.invokeMethod("filesOpened", null)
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

    private fun shareFile(file: File, result: MethodChannel.Result) {
        val uri = FileProvider.getUriForFile(this, "$packageName.files", file)
        val send = Intent(Intent.ACTION_SEND)
            .setType("application/octet-stream")
            .putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        // Lets the share sheet itself read the name.
        send.clipData = ClipData.newRawUri(file.name, uri)
        startActivity(Intent.createChooser(send, null))
        result.success(null)
    }

    private fun exportFile(file: File, result: MethodChannel.Result) {
        if (exportResult != null) {
            result.success(false)
            return
        }
        exportResult = result
        exportSource = file
        try {
            startActivityForResult(
                Intent(Intent.ACTION_CREATE_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("application/octet-stream")
                    .putExtra(Intent.EXTRA_TITLE, file.name),
                EXPORT_REQUEST,
            )
        } catch (error: ActivityNotFoundException) {
            exportResult = null
            result.error("no_picker", error.message, null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != EXPORT_REQUEST) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = exportResult ?: return
        exportResult = null
        val uri = data?.data
        val source = exportSource
        if (resultCode != Activity.RESULT_OK || uri == null || source == null) {
            result.success(false)
            return
        }
        try {
            contentResolver.openOutputStream(uri, "wt")!!.use { output ->
                source.inputStream().use { it.copyTo(output) }
            }
            result.success(true)
        } catch (error: Exception) {
            result.error("export_failed", error.message, null)
        }
    }

    private fun audioAccess(result: MethodChannel.Result) {
        if (checkSelfPermission(audioPermission) == PackageManager.PERMISSION_GRANTED) {
            result.success(true)
        } else if (accessResult != null) {
            result.success(false)
        } else {
            accessResult = result
            requestPermissions(arrayOf(audioPermission), AUDIO_REQUEST)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != AUDIO_REQUEST) return
        accessResult?.success(
            grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED,
        )
        accessResult = null
    }

    private companion object {
        const val AUDIO_REQUEST = 7401
        const val EXPORT_REQUEST = 7402
        const val MAX_OPENED_BYTES = 64 * 1024 + 1
        const val MAX_PLAYLIST_BYTES = 8 * 1024 * 1024
        val PLAYLIST_EXTENSIONS = setOf("m3u", "m3u8", "pls")

        // Kept while the activity comes and goes.
        val openedFiles = mutableListOf<String>()
        var channel: MethodChannel? = null
    }
}
