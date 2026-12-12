package com.ampedplayer.amped

import android.Manifest
import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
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
    private var tagWriteResult: MethodChannel.Result? = null
    private var tagWritePath: String? = null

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
                    "prepareTagWrite" ->
                        prepareTagWrite(call.argument<String>("path")!!, result)
                    "commitTagWrite" ->
                        commitTagWrite(
                            call.argument<String>("path")!!,
                            call.argument<String>("stagedPath")!!,
                            result,
                        )
                    "cancelTagWrite" ->
                        cancelTagWrite(call.argument<String>("stagedPath")!!, result)
                    "takeOpenedFiles" -> {
                        result.success(openedFiles.toList())
                        openedFiles.clear()
                    }
                    "shareFile" -> shareFile(File(call.argument<String>("path")!!), result)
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

    private fun prepareTagWrite(path: String, result: MethodChannel.Result) {
        try {
            val file = File(path).canonicalFile
            if (isAppOwned(file)) {
                result.success(mapOf("path" to file.path, "needsCommit" to false))
                return
            }
            val document = writableDocument(file)
            if (document != null) {
                stageTagWrite(file, document, result)
                return
            }
            if (tagWriteResult != null) {
                result.error("tag_write_busy", "Another folder request is open.", null)
                return
            }
            tagWriteResult = result
            tagWritePath = file.path
            startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
                    .addFlags(
                        Intent.FLAG_GRANT_READ_URI_PERMISSION or
                            Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                            Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
                    )
                    .putExtra(Intent.EXTRA_TITLE, "Allow Amped to edit this audio file"),
                TAG_WRITE_REQUEST,
            )
        } catch (error: Exception) {
            if (tagWriteResult === result) {
                tagWriteResult = null
                tagWritePath = null
            }
            result.error("tag_write_access", error.message, path)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != TAG_WRITE_REQUEST) return
        val result = tagWriteResult ?: return
        val path = tagWritePath
        tagWriteResult = null
        tagWritePath = null
        if (resultCode != RESULT_OK || data?.data == null || path == null) {
            result.error("tag_write_cancelled", "Folder access was not granted.", null)
            return
        }

        val uri = data.data!!
        try {
            val flags = data.flags and
                (Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
            if (uri.authority != EXTERNAL_STORAGE_AUTHORITY ||
                flags and Intent.FLAG_GRANT_READ_URI_PERMISSION == 0 ||
                flags and Intent.FLAG_GRANT_WRITE_URI_PERMISSION == 0
            ) {
                result.error(
                    "tag_write_access",
                    "Choose a readable and writable folder in shared storage.",
                    null,
                )
                return
            }
            val rootId = DocumentsContract.getTreeDocumentId(uri)
            val root = pathForDocumentId(rootId)
            val target = File(path).canonicalFile
            if (root == null || !isUnder(target, root)) {
                result.error(
                    "tag_write_folder",
                    "Choose a folder that contains this audio file.",
                    path,
                )
                return
            }
            contentResolver.takePersistableUriPermission(uri, flags)
            stageTagWrite(target, documentUri(uri, rootId, target, root), result)
        } catch (error: Exception) {
            result.error("tag_write_access", error.message, path)
        }
    }

    private fun commitTagWrite(path: String, stagedPath: String, result: MethodChannel.Result) {
        Thread {
            try {
                val target = File(path).canonicalFile
                val staged = checkedStagedFile(stagedPath)
                val document = writableDocument(target)
                    ?: throw SecurityException("Folder write access is no longer available.")
                val output = contentResolver.openOutputStream(document, "wt")
                    ?: throw IllegalStateException("Could not open the audio file for writing.")
                staged.inputStream().use { input ->
                    output.use { input.copyTo(it) }
                }
                Handler(Looper.getMainLooper()).post { result.success(null) }
            } catch (error: Exception) {
                Handler(Looper.getMainLooper()).post {
                    result.error("tag_write_failed", error.message, path)
                }
            }
        }.start()
    }

    private fun cancelTagWrite(stagedPath: String, result: MethodChannel.Result) {
        try {
            if (!checkedStagedFile(stagedPath).delete()) {
                throw IllegalStateException("Could not remove the temporary tag file.")
            }
            result.success(null)
        } catch (error: Exception) {
            result.error("tag_write_cleanup", error.message, null)
        }
    }

    private fun stageTagWrite(
        file: File,
        document: Uri,
        result: MethodChannel.Result,
    ) {
        Thread {
            try {
                val staged = stageTagWrite(file, document)
                Handler(Looper.getMainLooper()).post { result.success(staged) }
            } catch (error: Exception) {
                Handler(Looper.getMainLooper()).post {
                    result.error("tag_write_access", error.message, file.path)
                }
            }
        }.start()
    }

    private fun stageTagWrite(file: File, document: Uri): Map<String, Any> {
        val folder = File(cacheDir, "tag-writes")
        if (!folder.exists() && !folder.mkdirs()) {
            throw IllegalStateException("Could not create a temporary tag file.")
        }
        val extension = file.name.substringAfterLast('.', "")
        val suffix = if (extension.isEmpty()) "" else ".$extension"
        val staged = File(folder, "${UUID.randomUUID()}$suffix")
        try {
            val input = contentResolver.openInputStream(document)
                ?: throw IllegalStateException("Could not read the audio file.")
            input.use { source -> staged.outputStream().use { source.copyTo(it) } }
        } catch (error: Exception) {
            staged.delete()
            throw error
        }
        return mapOf("path" to staged.path, "needsCommit" to true)
    }

    private fun writableDocument(file: File): Uri? {
        val grants = contentResolver.persistedUriPermissions
            .filter {
                it.isWritePermission && it.uri.authority == EXTERNAL_STORAGE_AUTHORITY
            }
            .mapNotNull { uri ->
                try {
                    val rootId = DocumentsContract.getTreeDocumentId(uri.uri)
                    val root = pathForDocumentId(rootId) ?: return@mapNotNull null
                    if (isUnder(file, root)) Triple(uri.uri, rootId, root) else null
                } catch (_: IllegalArgumentException) {
                    null
                }
            }
            .sortedByDescending { it.third.path.length }
        val (tree, rootId, root) = grants.firstOrNull() ?: return null
        return documentUri(tree, rootId, file, root)
    }

    private fun documentUri(tree: Uri, rootId: String, file: File, root: File): Uri {
        val relative = file.path.removePrefix(root.path).trimStart('/')
        val documentId = if (relative.isEmpty()) rootId else "$rootId/$relative"
        return DocumentsContract.buildDocumentUriUsingTree(tree, documentId)
    }

    private fun pathForDocumentId(documentId: String): File? {
        val separator = documentId.indexOf(':')
        if (separator <= 0) return null
        val volume = documentId.substring(0, separator)
        val relative = documentId.substring(separator + 1)
        val root = if (volume == "primary") {
            Environment.getExternalStorageDirectory()
        } else {
            File("/storage", volume)
        }
        return File(root, relative).canonicalFile
    }

    private fun isUnder(file: File, root: File): Boolean =
        file.path == root.path || file.path.startsWith(root.path.trimEnd('/') + "/")

    private fun isAppOwned(file: File): Boolean {
        val roots = listOfNotNull(
            filesDir,
            cacheDir,
            noBackupFilesDir,
            getExternalFilesDir(null),
            externalCacheDir,
        ).map { it.canonicalFile }
        return roots.any { isUnder(file, it) }
    }

    private fun checkedStagedFile(path: String): File {
        val root = File(cacheDir, "tag-writes").canonicalFile
        val staged = File(path).canonicalFile
        if (!isUnder(staged, root) || !staged.isFile) {
            throw SecurityException("Invalid temporary tag file.")
        }
        return staged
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
        const val TAG_WRITE_REQUEST = 7402
        const val EXTERNAL_STORAGE_AUTHORITY = "com.android.externalstorage.documents"
        const val MAX_OPENED_BYTES = 64 * 1024 + 1
        const val MAX_PLAYLIST_BYTES = 8 * 1024 * 1024
        val PLAYLIST_EXTENSIONS = setOf("m3u", "m3u8", "pls")

        // Kept while the activity comes and goes.
        val openedFiles = mutableListOf<String>()
        var channel: MethodChannel? = null
    }
}
