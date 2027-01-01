package com.ampedplayer.amped_device

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.net.ConnectivityManager
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.Log
import android.view.WindowManager
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.UUID

/// Answers the `amped/device` channel on Android: media access, the copies of
/// the files other apps asked Amped to open, staging tag writes and sharing.
///
/// The generated plugin registrar registers this with every engine, so the
/// channel also answers on the headless engine the playback service makes when
/// the app restarts from a media button, a notification or the service itself.
/// Where no activity is around, the calls that need a window answer with an
/// error or an empty result instead of failing as unimplemented.
class AmpedDevicePlugin : FlutterPlugin, ActivityAware {
    private lateinit var context: Context
    private var activity: Activity? = null
    private var mediaResult: MethodChannel.Result? = null
    private var videoExtensions: Set<String> = emptySet()
    private var videoAwake = false
    private var videoFolderResult: MethodChannel.Result? = null
    private var mediaAccessResult: MethodChannel.Result? = null
    private var tagWriteResult: MethodChannel.Result? = null
    private var tagWritePath: String? = null
    private var attachedChannel: MethodChannel? = null
    private var wifiLock: WifiManager.WifiLock? = null
    private var wakeLock: PowerManager.WakeLock? = null

    // What reading the audio and the videos in shared storage takes: one
    // permission covers both on older releases, two from API 33.
    private fun storagePermissions(audio: Boolean, video: Boolean): List<String> =
        when {
            !audio && !video -> emptyList()
            Build.VERSION.SDK_INT < 33 ->
                listOf(Manifest.permission.READ_EXTERNAL_STORAGE)
            else ->
                listOfNotNull(
                    if (audio) Manifest.permission.READ_MEDIA_AUDIO else null,
                    if (video) Manifest.permission.READ_MEDIA_VIDEO else null,
                )
        }

    private val permissionListener =
        PluginRegistry.RequestPermissionsResultListener { requestCode, _, grantResults ->
            if (requestCode != MEDIA_ACCESS_REQUEST) {
                return@RequestPermissionsResultListener false
            }
            mediaAccessResult?.success(
                grantResults.all { it == PackageManager.PERMISSION_GRANTED },
            )
            mediaAccessResult = null
            true
        }

    private val documentTreeListener =
        PluginRegistry.ActivityResultListener { requestCode, resultCode, data ->
            if (requestCode == MEDIA_PICK_REQUEST) {
                onMediaPicked(resultCode, data)
                return@ActivityResultListener true
            }
            if (requestCode == VIDEO_FOLDER_REQUEST) {
                onVideoFolderPicked(resultCode, data)
                return@ActivityResultListener true
            }
            if (requestCode != TAG_WRITE_REQUEST) return@ActivityResultListener false
            onDocumentTreePicked(resultCode, data)
            true
        }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        val attached = MethodChannel(binding.binaryMessenger, CHANNEL)
        attached.setMethodCallHandler { call, result -> onMethodCall(call, result) }
        attachedChannel = attached
        channel = attached
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        setCastAwake(false)
        attachedChannel?.setMethodCallHandler(null)
        if (channel === attachedChannel) channel = null
        attachedChannel = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        binding.addRequestPermissionsResultListener(permissionListener)
        binding.addActivityResultListener(documentTreeListener)
        // A recreated window does not keep the flag.
        if (videoAwake) setVideoAwake(true)
    }

    override fun onDetachedFromActivity() {
        activity = null
        // Nothing is left to answer a question that waited on this window.
        mediaResult?.success(null)
        mediaResult = null
        videoFolderResult?.success(null)
        videoFolderResult = null
        mediaAccessResult?.success(false)
        mediaAccessResult = null
        tagWriteResult?.error(
            "tag_write_cancelled",
            "Folder access was not granted.",
            null,
        )
        tagWriteResult = null
        tagWritePath = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        // A new binding, which has none of the listeners.
        onAttachedToActivity(binding)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    private fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "mediaAccess" -> mediaAccess(call, result)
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
            "openSettings" -> openSettings(result)
            "isMetered" -> result.success(isMetered())
            "fromStore" -> result.success(fromStore())
            "castAwake" -> {
                setCastAwake(call.argument<Boolean>("awake") == true)
                result.success(null)
            }
            "videoAwake" -> {
                setVideoAwake(call.argument<Boolean>("awake") == true)
                result.success(null)
            }
            "pickMedia" ->
                pickMedia(
                    call.argument<List<String>>("videoExtensions")!!,
                    call.argument<List<String>>("audioExtensions")!!,
                    result,
                )
            "pickVideoFolder" -> pickVideoFolder(result)
            "videoFolderFiles" ->
                videoFolderFiles(
                    Uri.parse(call.argument<String>("id")!!),
                    call.argument<List<String>>("extensions")!!.toSet(),
                    result,
                )
            "forgetVideoFolder" -> {
                forgetVideoFolder(Uri.parse(call.argument<String>("id")!!))
                result.success(null)
            }
            "installApk" -> installApk(File(call.argument<String>("path")!!), result)
            "videoFrame" -> videoFrame(call.argument<String>("path")!!, result)
            else -> result.notImplemented()
        }
    }

    /// Holds the Wi-Fi and the processor awake while a device plays from this
    /// phone, which serves it the files with the screen off too.
    private fun setCastAwake(awake: Boolean) {
        if (!awake) {
            wifiLock?.let { if (it.isHeld) it.release() }
            wakeLock?.let { if (it.isHeld) it.release() }
            wifiLock = null
            wakeLock = null
            return
        }
        if (wakeLock != null) return
        val wifi = context.getSystemService(Context.WIFI_SERVICE) as WifiManager
        // Newer Android treats this as a mode that only acts with the screen
        // on; older versions keep the Wi-Fi awake with it off.
        @Suppress("DEPRECATION")
        wifiLock = wifi.createWifiLock(WifiManager.WIFI_MODE_FULL_HIGH_PERF, CAST_TAG).apply {
            setReferenceCounted(false)
            acquire()
        }
        val power = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, CAST_TAG).apply {
            setReferenceCounted(false)
            acquire()
        }
    }

    /// The system's picker for audio and video files.
    private fun pickMedia(
        videoExtensions: List<String>,
        audioExtensions: List<String>,
        result: MethodChannel.Result,
    ) {
        val current = activity
        if (current == null || mediaResult != null) {
            result.success(null)
            return
        }
        mediaResult = result
        this.videoExtensions = videoExtensions.toSet()
        try {
            current.startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("*/*")
                    .putExtra(
                        Intent.EXTRA_MIME_TYPES,
                        // Not every format Amped plays is audio to Android: it
                        // has no type for some, such as WavPack, and another
                        // for others (.mpc is a certificate to it). A file that
                        // is none of them is counted as unsupported.
                        (
                            listOf("audio/*", "video/*", "application/ogg", "application/octet-stream") +
                                audioExtensions.mapNotNull(
                                    MimeTypeMap.getSingleton()::getMimeTypeFromExtension,
                                )
                        ).distinct().toTypedArray(),
                    )
                    .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true),
                MEDIA_PICK_REQUEST,
            )
        } catch (e: ActivityNotFoundException) {
            mediaResult = null
            result.error("pick_media", e.message, null)
        }
    }

    private fun onMediaPicked(resultCode: Int, data: Intent?) {
        val result = mediaResult ?: return
        mediaResult = null
        if (resultCode != Activity.RESULT_OK || data == null) {
            result.success(null)
            return
        }
        val clip = data.clipData
        val uris = if (clip != null) {
            (0 until clip.itemCount).map { clip.getItemAt(it).uri }
        } else {
            listOfNotNull(data.data)
        }
        val extensions = videoExtensions
        // Names are queried and sounds copied, which a cloud provider makes slow.
        Thread {
            val picked =
                try {
                    sortPicked(uris, extensions)
                } catch (e: Exception) {
                    // A document provider can throw anything.
                    Log.w("AmpedDevice", "Could not take the picked files", e)
                    null
                }
            Handler(Looper.getMainLooper()).post {
                if (picked == null) {
                    result.error("pick_media", "Could not take the files.", null)
                } else {
                    result.success(picked)
                }
            }
        }.start()
    }

    /// The videos as their content address and, after a `#`, their name,
    /// keeping the right to read them across restarts; the rest as copies.
    private fun sortPicked(uris: List<Uri>, videoExtensions: Set<String>): Map<String, Any> {
        val videos = mutableListOf<String>()
        val files = mutableListOf<String>()
        var skipped = 0
        var failed = 0
        val staging = File(context.cacheDir, "picked")
        // What a pick long ago left behind; a recent one may still be copying.
        val stale = System.currentTimeMillis() - STALE_STAGING_MS
        staging.listFiles()?.filter { it.lastModified() < stale }
            ?.forEach { it.deleteRecursively() }
        for (uri in uris) {
            val name = displayName(uri) ?: uri.lastPathSegment ?: "file"
            if (name.substringAfterLast('.', "").lowercase() in videoExtensions) {
                keepReading(uri)
                videos.add("$uri#${Uri.encode(name)}")
                continue
            }
            if (context.contentResolver.getType(uri)?.startsWith("video/") == true) {
                skipped++
                continue
            }
            try {
                val folder = File(staging, UUID.randomUUID().toString())
                folder.mkdirs()
                val copy = File(folder, name.replace('/', '_'))
                context.contentResolver.openInputStream(uri)!!.use { input ->
                    copy.outputStream().use { input.copyTo(it) }
                }
                files.add(copy.path)
            } catch (e: Exception) {
                Log.w("AmpedDevice", "Could not copy a picked file", e)
                failed++
            }
        }
        return mapOf(
            "videos" to videos,
            "files" to files,
            "skipped" to skipped,
            "failed" to failed,
        )
    }

    private fun keepReading(uri: Uri) {
        try {
            context.contentResolver.takePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION,
            )
        } catch (e: SecurityException) {
            // Readable until the app closes.
            Log.w("AmpedDevice", "Could not keep access to a picked video", e)
        }
    }

    private fun pickVideoFolder(result: MethodChannel.Result) {
        val current = activity
        if (current == null || videoFolderResult != null) {
            result.success(null)
            return
        }
        videoFolderResult = result
        try {
            current.startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT_TREE),
                VIDEO_FOLDER_REQUEST,
            )
        } catch (e: ActivityNotFoundException) {
            videoFolderResult = null
            result.error("pick_video_folder", e.message, null)
        }
    }

    private fun onVideoFolderPicked(resultCode: Int, data: Intent?) {
        val result = videoFolderResult ?: return
        videoFolderResult = null
        val tree = data?.data
        if (resultCode != Activity.RESULT_OK || tree == null) {
            result.success(null)
            return
        }
        keepReading(tree)
        val rootId = DocumentsContract.getTreeDocumentId(tree)
        val name =
            displayName(DocumentsContract.buildDocumentUriUsingTree(tree, rootId))
                ?: rootId.substringAfterLast('/').substringAfterLast(':')
        result.success(mapOf("id" to tree.toString(), "name" to name))
    }

    private fun videoFolderFiles(
        tree: Uri,
        extensions: Set<String>,
        result: MethodChannel.Result,
    ) {
        Thread {
            val found =
                try {
                    listVideos(tree, extensions)
                } catch (e: Exception) {
                    // Gone, no longer granted, or the provider failed.
                    Log.w("AmpedDevice", "Could not read a video folder", e)
                    null
                }
            Handler(Looper.getMainLooper()).post { result.success(found) }
        }.start()
    }

    /// The videos under [tree] as their content address and, after a `#`,
    /// their name.
    private fun listVideos(tree: Uri, extensions: Set<String>): List<String> {
        val found = mutableListOf<String>()
        val columns = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
        )
        val rootId = DocumentsContract.getTreeDocumentId(tree)
        val folders = ArrayDeque(listOf(rootId))
        val seen = mutableSetOf(rootId)
        while (folders.isNotEmpty()) {
            val folder = folders.removeFirst()
            val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, folder)
            val rows =
                try {
                    context.contentResolver.query(children, columns, null, null, null)
                        ?: throw IllegalStateException("The provider gave no listing")
                } catch (e: Exception) {
                    // Only the picked folder itself must be readable.
                    if (folder == rootId) throw e
                    Log.w("AmpedDevice", "Could not read a folder inside", e)
                    continue
                }
            rows.use {
                while (it.moveToNext()) {
                    val id = it.getString(0) ?: continue
                    val name = it.getString(1) ?: continue
                    if (name.startsWith(".")) continue
                    if (it.getString(2) == DocumentsContract.Document.MIME_TYPE_DIR) {
                        if (seen.add(id)) folders.add(id)
                    } else if (name.substringAfterLast('.', "").lowercase() in extensions) {
                        val uri = DocumentsContract.buildDocumentUriUsingTree(tree, id)
                        found.add("$uri#${Uri.encode(name)}")
                    }
                }
            }
        }
        return found
    }

    /// A JPEG frame of the video at [address], a content address or a file
    /// path, for the library to show when a video has no poster. Null when
    /// no frame could be read.
    private fun videoFrame(address: String, result: MethodChannel.Result) {
        // Reading a frame decodes video, which a cloud provider makes slow.
        Thread {
            val frame =
                try {
                    val retriever = MediaMetadataRetriever()
                    try {
                        if (address.startsWith("content://")) {
                            retriever.setDataSource(context, Uri.parse(address))
                        } else {
                            retriever.setDataSource(address)
                        }
                        val bitmap =
                            retriever.getFrameAtTime(
                                0,
                                MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                            )
                        if (bitmap == null) {
                            null
                        } else {
                            val out = ByteArrayOutputStream()
                            bitmap.compress(Bitmap.CompressFormat.JPEG, 85, out)
                            out.toByteArray()
                        }
                    } finally {
                        retriever.release()
                    }
                } catch (e: Exception) {
                    // Gone, no longer granted, or not a video.
                    Log.w("AmpedDevice", "Could not read a frame of a video", e)
                    null
                }
            Handler(Looper.getMainLooper()).post { result.success(frame) }
        }.start()
    }

    private fun forgetVideoFolder(tree: Uri) {
        val grant = context.contentResolver.persistedUriPermissions
            .firstOrNull { it.uri == tree }
        // A grant to write is the tag editor's, which keeps it.
        if (grant == null || grant.isWritePermission) return
        context.contentResolver.releasePersistableUriPermission(
            tree,
            Intent.FLAG_GRANT_READ_URI_PERMISSION,
        )
    }

    private fun displayName(uri: Uri): String? =
        try {
            context.contentResolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME),
                null,
                null,
                null,
            )?.use { if (it.moveToFirst()) it.getString(0) else null }
        } catch (e: Exception) {
            // A document provider can throw anything.
            Log.w("AmpedDevice", "Could not read the name of a picked file", e)
            null
        }

    /// Keeps the screen on while a video plays.
    private fun setVideoAwake(awake: Boolean) {
        videoAwake = awake
        val window = activity?.window ?: return
        if (awake) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    /** Whether data is paid for on the active network. */
    private fun isMetered(): Boolean =
        (context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager)
            .isActiveNetworkMetered

    /// Whether Google Play installed this copy of the app. Restoring a phone
    /// can start the install from elsewhere and still record Play as the
    /// installer, so either name counts. Unknown counts as from Play.
    private fun fromStore(): Boolean =
        try {
            val packages = context.packageManager
            val name = context.packageName
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val source = packages.getInstallSourceInfo(name)
                source.installingPackageName == PLAY_STORE ||
                    source.initiatingPackageName == PLAY_STORE
            } else {
                @Suppress("DEPRECATION")
                packages.getInstallerPackageName(name) == PLAY_STORE
            }
        } catch (error: Exception) {
            true
        }

    /// Whether reading the audio, the videos or both in shared storage is
    /// allowed, asking the first time. Without a window there is nothing to
    /// ask through, so the answer is no.
    private fun mediaAccess(call: MethodCall, result: MethodChannel.Result) {
        val audio = call.argument<Boolean>("audio") ?: true
        val video = call.argument<Boolean>("video") ?: false
        val wanted = storagePermissions(audio, video)
        if (wanted.all {
                context.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED
            }
        ) {
            result.success(true)
            return
        }
        val current = activity
        if (current == null || mediaAccessResult != null) {
            result.success(false)
            return
        }
        mediaAccessResult = result
        current.requestPermissions(wanted.toTypedArray(), MEDIA_ACCESS_REQUEST)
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
            val current = activity
            if (current == null) {
                result.error(
                    "tag_write_no_window",
                    "Choosing a folder to write to needs the app's window.",
                    path,
                )
                return
            }
            if (tagWriteResult != null) {
                result.error("tag_write_busy", "Another folder request is open.", null)
                return
            }
            tagWriteResult = result
            tagWritePath = file.path
            current.startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
                    .addFlags(
                        Intent.FLAG_GRANT_READ_URI_PERMISSION or
                            Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                            Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
                    )
                    .putExtra(
                        Intent.EXTRA_TITLE,
                        "Allow Amped to edit this audio file",
                    ),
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

    /// The folder the user picked for a tag write.
    private fun onDocumentTreePicked(resultCode: Int, data: Intent?) {
        val result = tagWriteResult ?: return
        val path = tagWritePath
        tagWriteResult = null
        tagWritePath = null
        if (resultCode != Activity.RESULT_OK || data?.data == null || path == null) {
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
            context.contentResolver.takePersistableUriPermission(uri, flags)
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
                val output = context.contentResolver.openOutputStream(document, "wt")
                    ?: throw IllegalStateException(
                        "Could not open the audio file for writing.",
                    )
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

    private fun shareFile(file: File, result: MethodChannel.Result) {
        val current = activity
        if (current == null) {
            result.error("no_window", "Sharing needs the app's window.", null)
            return
        }
        val uri = FileProvider.getUriForFile(current, "${current.packageName}.files", file)
        val send = Intent(Intent.ACTION_SEND)
            .setType("application/octet-stream")
            .putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        // Lets the share sheet itself read the name.
        send.clipData = ClipData.newRawUri(file.name, uri)
        current.startActivity(Intent.createChooser(send, null))
        result.success(null)
    }

    /// Opens Android's installer for a downloaded update, which asks the user
    /// to allow installs from Amped the first time and checks that the APK is
    /// signed as this app is.
    private fun installApk(file: File, result: MethodChannel.Result) {
        val current = activity
        if (current == null) {
            result.success(false)
            return
        }
        try {
            val uri =
                FileProvider.getUriForFile(current, "${current.packageName}.files", file)
            current.startActivity(
                Intent(Intent.ACTION_VIEW)
                    .setDataAndType(uri, "application/vnd.android.package-archive")
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
            )
            result.success(true)
        } catch (error: Exception) {
            result.error("install_failed", error.message, file.path)
        }
    }

    private fun openSettings(result: MethodChannel.Result) {
        val current = activity
        if (current == null) {
            result.error("no_window", "Settings need the app's window.", null)
            return
        }
        current.startActivity(
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", current.packageName, null),
            ),
        )
        result.success(null)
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
        val folder = File(context.cacheDir, "tag-writes")
        if (!folder.exists() && !folder.mkdirs()) {
            throw IllegalStateException("Could not create a temporary tag file.")
        }
        val extension = file.name.substringAfterLast('.', "")
        val suffix = if (extension.isEmpty()) "" else ".$extension"
        val staged = File(folder, "${UUID.randomUUID()}$suffix")
        try {
            val input = context.contentResolver.openInputStream(document)
                ?: throw IllegalStateException("Could not read the audio file.")
            input.use { source -> staged.outputStream().use { source.copyTo(it) } }
        } catch (error: Exception) {
            staged.delete()
            throw error
        }
        return mapOf("path" to staged.path, "needsCommit" to true)
    }

    private fun writableDocument(file: File): Uri? {
        val grants = context.contentResolver.persistedUriPermissions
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
            context.filesDir,
            context.cacheDir,
            context.noBackupFilesDir,
            context.getExternalFilesDir(null),
            context.externalCacheDir,
        ).map { it.canonicalFile }
        return roots.any { isUnder(file, it) }
    }

    private fun checkedStagedFile(path: String): File {
        val root = File(context.cacheDir, "tag-writes").canonicalFile
        val staged = File(path).canonicalFile
        if (!isUnder(staged, root) || !staged.isFile) {
            throw SecurityException("Invalid temporary tag file.")
        }
        return staged
    }

    companion object {
        private const val CAST_TAG = "amped:cast"

        /// The package that installs what comes from Google Play.
        private const val PLAY_STORE = "com.android.vending"

        /// The channel the app's Dart side and both runners share.
        const val CHANNEL = "amped/device"

        /// The copies of the files other apps asked Amped to open, waiting for
        /// Dart to take them. Kept here while the engine comes and goes.
        val openedFiles = mutableListOf<String>()

        /// The channel of the engine that runs, so the activity can tell Dart
        /// that a file arrived. Null while no engine runs.
        var channel: MethodChannel? = null

        private const val MEDIA_ACCESS_REQUEST = 7401
        private const val TAG_WRITE_REQUEST = 7402
        private const val MEDIA_PICK_REQUEST = 7404
        private const val VIDEO_FOLDER_REQUEST = 7405
        private const val STALE_STAGING_MS = 24L * 60 * 60 * 1000
        private const val EXTERNAL_STORAGE_AUTHORITY =
            "com.android.externalstorage.documents"
    }
}