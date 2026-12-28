package com.krietas.app

import android.app.Activity
import android.content.ClipData
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.media.MediaMetadataRetriever
import android.os.ParcelFileDescriptor
import android.provider.DocumentsContract
import android.provider.MediaStore
import androidx.core.content.FileProvider
import android.content.Intent
import android.net.Uri
import android.webkit.MimeTypeMap
import android.provider.OpenableColumns
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.InputStream
import java.util.UUID
import java.util.concurrent.Executors

/** System-granted, per-document access. Reads happen off the UI thread. */
class AttachmentPicker(private val activity: Activity, messenger: BinaryMessenger) {
    private val queue = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val sources = mutableMapOf<String, Uri>()
    private val streams = mutableMapOf<String, InputStream>()
    private var pending: MethodChannel.Result? = null
    private var capture: File? = null
    private val temporary = mutableMapOf<String, File>()
    val requestCode = 7621
    val exportCode = 7622
    private var export: Pair<MethodChannel.Result, ByteArray>? = null

    init {
        MethodChannel(messenger, "krietas/files").setMethodCallHandler { call, result ->
            when (call.method) {
                "pick" -> pick(call.arguments as? String, result)
                "export" -> export(call.argument("name")!!, call.argument("type")!!, call.argument("bytes")!!, result)
                "share" -> share(call.argument("name")!!, call.argument("type")!!, call.argument("bytes")!!, result)
                "picture" -> background(result) { picture(owned(call.arguments as String)) }
                "view" -> view(call.arguments as String, result)
                "directory" -> result.success(File(activity.noBackupFilesDir, "attachments").absolutePath)
                "begin", "read", "close", "release" -> background(result) {
                    val id = call.arguments as String
                    when (call.method) {
                        "begin" -> {
                            streams.remove(id)?.close()
                            streams[id] = activity.contentResolver.openInputStream(sources.getValue(id))
                                ?: error("File unavailable")
                            null
                        }
                        "read" -> {
                            val buffer = ByteArray(256 * 1024)
                            val count = streams.getValue(id).read(buffer)
                            if (count < 0) null else buffer.copyOf(count)
                        }
                        else -> {
                            streams.remove(id)?.close()
                            if (call.method == "release") { sources.remove(id); temporary.remove(id)?.delete() }
                            null
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Only files this app imported may be shown. */
    private fun owned(path: String): File {
        val root = File(activity.noBackupFilesDir, "attachments").canonicalFile
        val file = File(path).canonicalFile
        require(file.isFile && file.path.startsWith(root.path + File.separator)) { "Not an attachment" }
        return file
    }

    /** First video frame or first PDF page, small enough for a preview. */
    private fun picture(file: File): ByteArray? {
        val width = 1080
        val image: Bitmap? = if (file.extension.equals("pdf", true)) {
            ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { source ->
                PdfRenderer(source).use { pdf ->
                    if (pdf.pageCount == 0) null else pdf.openPage(0).use { page ->
                        val height = (width.toLong() * page.height / page.width).coerceIn(1, 4096).toInt()
                        Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888).also {
                            it.eraseColor(Color.WHITE)
                            page.render(it, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                        }
                    }
                }
            }
        } else {
            val media = MediaMetadataRetriever()
            try {
                media.setDataSource(file.path)
                media.getFrameAtTime(0)
            } finally {
                media.release()
            }
        }
        return image?.let {
            val small = if (it.width <= width) it else Bitmap.createScaledBitmap(it, width, it.height * width / it.width, true)
            ByteArrayOutputStream().also { out -> small.compress(Bitmap.CompressFormat.JPEG, 85, out) }.toByteArray()
        }
    }

    /** Opens a temporary copy, so the private original is never handed out. */
    private fun view(path: String, result: MethodChannel.Result) {
        queue.execute {
            val shown = runCatching {
                val source = owned(path)
                val dir = File(activity.cacheDir, "exports").apply { deleteRecursively(); mkdirs() }
                val copy = source.copyTo(File(dir, source.name))
                val uri = FileProvider.getUriForFile(activity, activity.packageName + ".attachments", copy)
                val type = MimeTypeMap.getSingleton().getMimeTypeFromExtension(copy.extension.lowercase())
                Intent(Intent.ACTION_VIEW).setDataAndType(uri, type ?: "application/octet-stream")
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }.getOrNull()
            main.post {
                result.success(shown != null && runCatching { activity.startActivity(shown) }.isSuccess)
            }
        }
    }

    /** The person picks the place, so no storage permission is needed. */
    private fun export(name: String, type: String, bytes: ByteArray, result: MethodChannel.Result) {
        if (export != null) {
            result.error("busy", "Another file is being saved.", null)
            return
        }
        export = result to bytes
        try {
            activity.startActivityForResult(
                Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE)
                    .setType(type).putExtra(Intent.EXTRA_TITLE, name),
                exportCode,
            )
        } catch (_: Exception) {
            export = null
            result.error("export_unavailable", "No place to save files.", null)
        }
    }

    fun exported(resultCode: Int, data: Intent?) {
        val (result, bytes) = export ?: return
        export = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(false)
            return
        }
        queue.execute {
            try {
                (activity.contentResolver.openOutputStream(uri, "w") ?: error("Unavailable")).use { it.write(bytes) }
                main.post { result.success(true) }
            } catch (_: Exception) {
                runCatching { DocumentsContract.deleteDocument(activity.contentResolver, uri) }
                main.post { result.error("export_failed", "Unable to save the file.", null) }
            }
        }
    }

    private fun share(name: String, type: String, bytes: ByteArray, result: MethodChannel.Result) {
        queue.execute {
            try {
                // Only the latest shared file is kept, in the private cache.
                val dir = File(activity.cacheDir, "exports").apply { deleteRecursively(); mkdirs() }
                val file = File(dir, name).apply { writeBytes(bytes) }
                val uri = FileProvider.getUriForFile(activity, activity.packageName + ".attachments", file)
                val send = Intent(Intent.ACTION_SEND).setType(type).putExtra(Intent.EXTRA_STREAM, uri)
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                send.clipData = ClipData.newRawUri(name, uri)
                main.post {
                    try {
                        activity.startActivity(Intent.createChooser(send, null))
                        result.success(true)
                    } catch (_: Exception) {
                        result.error("share_unavailable", "Unable to share the file.", null)
                    }
                }
            } catch (_: Exception) {
                main.post { result.error("export_failed", "Unable to share the file.", null) }
            }
        }
    }

    private fun background(result: MethodChannel.Result, action: () -> Any?) {
        queue.execute {
            try {
                val value = action()
                main.post { result.success(value) }
            } catch (_: Exception) {
                main.post { result.error("file_unavailable", "Unable to read the selected file.", null) }
            }
        }
    }

    private fun pick(use: String?, result: MethodChannel.Result) {
        if (pending != null) {
            result.error("busy", "Another picker is open.", null)
            return
        }
        if (use == "camera") {
            try {
                val dir = File(activity.cacheDir, "camera").apply { mkdirs() }
                val file = File.createTempFile("capture-", ".jpg", dir)
                capture = file
                val uri = FileProvider.getUriForFile(activity, activity.packageName + ".attachments", file)
                val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
                    putExtra(MediaStore.EXTRA_OUTPUT, uri)
                    clipData = ClipData.newRawUri("capture", uri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                }
                pending = result
                activity.startActivityForResult(intent, requestCode)
            } catch (_: Exception) {
                capture?.delete()
                capture = null
                pending = null
                result.error("camera_unavailable", "Camera unavailable.", null)
            }
            return
        }
        val types = when (use) {
            "image" -> arrayOf("image/*")
            "media" -> arrayOf("image/*", "video/*")
            "document" -> arrayOf("image/png", "image/jpeg", "application/pdf", "application/msword",
                "application/vnd.openxmlformats-officedocument.wordprocessingml.document")
            "deliverable" -> arrayOf("image/*", "video/*", "application/pdf")
            else -> arrayOf("*/*")
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE)
            .setType(if (types.size == 1) types.first() else "*/*")
            .putExtra(Intent.EXTRA_MIME_TYPES, types)
        pending = result
        try { activity.startActivityForResult(intent, requestCode) }
        catch (_: Exception) {
            pending = null
            result.error("picker_unavailable", "No file picker available.", null)
        }
    }

    fun picked(resultCode: Int, data: Intent?) {
        val result = pending ?: return
        pending = null
        val photo = capture
        capture = null
        if (photo != null) {
            val uri = FileProvider.getUriForFile(activity, activity.packageName + ".attachments", photo)
            activity.revokeUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
            if (resultCode != Activity.RESULT_OK || photo.length() == 0L) {
                photo.delete()
                if (resultCode == Activity.RESULT_OK) result.error("capture_failed", "No image was captured.", null)
                else result.success(null)
                return
            }
            background(result) {
                val id = UUID.randomUUID().toString()
                sources[id] = uri
                temporary[id] = photo
                mapOf("id" to id, "name" to "document.jpg", "size" to photo.length())
            }
            return
        }
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        background(result) {
            var name = "attachment"
            var size: Long? = null
            activity.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null)?.use {
                if (it.moveToFirst()) {
                    if (!it.isNull(0)) name = it.getString(0)
                    if (!it.isNull(1)) size = it.getLong(1).takeIf { length -> length >= 0 }
                }
            }
            val id = UUID.randomUUID().toString()
            sources[id] = uri
            mapOf("id" to id, "name" to name, "size" to size)
        }
    }

    fun dispose() {
        export?.first?.success(false)
        export = null
        pending?.success(null)
        pending = null
        capture?.delete()
        capture = null
        queue.execute {
            temporary.values.forEach { it.delete() }
            temporary.clear()
            streams.values.forEach { runCatching { it.close() } }
            streams.clear()
            sources.clear()
        }
        queue.shutdown()
    }
}
