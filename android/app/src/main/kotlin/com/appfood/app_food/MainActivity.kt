package com.appfood.app_food

import android.content.Intent
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    private val methodChannelName = "com.appfood.app_food/share"
    private val eventChannelName = "com.appfood.app_food/share_events"
    private val maxCopyBytes = 300L * 1024L * 1024L

    private var initialShare: HashMap<String, Any?>? = null
    private var lastFingerprint: String? = null
    private var lastFingerprintAt: Long = 0L
    private var eventSink: EventChannel.EventSink? = null
    private val pendingEvents = ArrayDeque<HashMap<String, Any?>>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "getInitialShare") {
                    val share = initialShare
                    initialShare = null
                    result.success(share)
                } else {
                    result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
            .setStreamHandler(
                object : EventChannel.StreamHandler {
                    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                        eventSink = events
                        while (pendingEvents.isNotEmpty()) {
                            events?.success(pendingEvents.removeFirst())
                        }
                    }

                    override fun onCancel(arguments: Any?) {
                        eventSink = null
                    }
                },
            )

        extractShare(intent)?.let { share ->
            initialShare = share
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val share = extractShare(intent) ?: return
        val sink = eventSink
        if (sink != null) {
            sink.success(share)
        } else {
            pendingEvents.add(share)
        }
    }

    private fun extractShare(intent: Intent?): HashMap<String, Any?>? {
        if (intent == null) return null
        if (intent.action != Intent.ACTION_SEND) return null

        val text = intent.getStringExtra(Intent.EXTRA_TEXT)
            ?: intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
            ?: clipText(intent)
        val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT)
            ?: intent.getCharSequenceExtra(Intent.EXTRA_SUBJECT)?.toString()
        val streamUri = streamUri(intent)
        val streamMime = streamUri?.let { contentResolver.getType(it) }
        val mimeType = streamMime ?: intent.type

        val fingerprint = "${intent.action}|${text.orEmpty()}|${streamUri ?: ""}"
        val now = System.currentTimeMillis()
        if (fingerprint == lastFingerprint && now - lastFingerprintAt < 2000) {
            return null
        }
        lastFingerprint = fingerprint
        lastFingerprintAt = now

        var localFilePath: String? = null
        var copyError: String? = null
        if (streamUri != null) {
            grantUriRead(intent, streamUri)
            try {
                localFilePath = copyUriToInbox(streamUri, mimeType)
            } catch (e: Exception) {
                copyError = e.message ?: "copy_failed"
            }
        }

        if (text.isNullOrBlank() && localFilePath == null && copyError == null) {
            return null
        }

        return hashMapOf(
            "id" to fingerprintHash(fingerprint),
            "text" to text,
            "subject" to subject,
            "uri" to streamUri?.toString(),
            "mimeType" to mimeType,
            "localFilePath" to localFilePath,
            "copyError" to copyError,
        )
    }

    private fun clipText(intent: Intent): String? {
        val clip = intent.clipData ?: return null
        if (clip.itemCount == 0) return null
        return clip.getItemAt(0).text?.toString()
            ?: clip.getItemAt(0).uri?.toString()
    }

    private fun streamUri(intent: Intent): Uri? {
        val extra = parcelableUri(intent)
        if (extra != null) return extra
        val clip = intent.clipData ?: return null
        if (clip.itemCount == 0) return null
        return clip.getItemAt(0).uri
    }

    @Suppress("DEPRECATION")
    private fun parcelableUri(intent: Intent): Uri? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }
    }

    private fun grantUriRead(intent: Intent, uri: Uri) {
        try {
            val flags = intent.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION
            if (flags != 0) {
                try {
                    contentResolver.takePersistableUriPermission(
                        uri,
                        Intent.FLAG_GRANT_READ_URI_PERMISSION,
                    )
                } catch (_: SecurityException) {
                    // Grant temporaire du partage : suffisant si on copie immédiatement.
                }
            }
        } catch (_: Exception) {
        }
    }

    private fun copyUriToInbox(uri: Uri, mimeType: String?): String {
        val ext = extensionFor(uri, mimeType)
        val dir = File(filesDir, "shared_inbox")
        if (!dir.exists()) {
            dir.mkdirs()
        }
        val dest = File(dir, "share_${System.currentTimeMillis()}$ext")
        if (uri.scheme == "file") {
            val source = uri.path?.let { File(it) }
            if (source != null && source.isFile && source.canRead()) {
                if (source.length() <= 0L) {
                    throw IOException("empty_file")
                }
                if (source.length() > maxCopyBytes) {
                    throw IOException("file_too_large")
                }
                source.copyTo(dest, overwrite = true)
                return dest.absolutePath
            }
        }
        val input = contentResolver.openInputStream(uri)
            ?: throw IOException("unable_to_open_stream")
        input.use { stream ->
            dest.outputStream().use { output ->
                val buffer = ByteArray(64 * 1024)
                var total = 0L
                while (true) {
                    val read = stream.read(buffer)
                    if (read <= 0) break
                    total += read
                    if (total > maxCopyBytes) {
                        dest.delete()
                        throw IOException("file_too_large")
                    }
                    output.write(buffer, 0, read)
                }
            }
        }
        if (!dest.exists() || dest.length() <= 0L) {
            dest.delete()
            throw IOException("empty_file")
        }
        return dest.absolutePath
    }

    private fun extensionFor(uri: Uri, mimeType: String?): String {
        val mime = mimeType?.lowercase()
        if (mime != null) {
            val fromMime = when {
                mime == "video/mp4" || mime == "video/mpeg" -> ".mp4"
                mime == "video/webm" -> ".webm"
                mime == "video/quicktime" -> ".mov"
                mime == "video/x-matroska" -> ".mkv"
                mime == "video/3gpp" || mime == "video/3gpp2" -> ".3gp"
                mime.startsWith("video/") -> ".mp4"
                mime == "image/png" -> ".png"
                mime == "image/webp" -> ".webp"
                mime == "image/gif" -> ".gif"
                mime.startsWith("image/") -> ".jpg"
                else -> null
            }
            if (fromMime != null) return fromMime
        }
        val last = uri.lastPathSegment
        val dot = last?.lastIndexOf('.') ?: -1
        if (last != null && dot >= 0 && dot < last.length - 1) {
            val candidate = last.substring(dot).lowercase()
            if (candidate in allowedExtensions) return candidate
        }
        return ".bin"
    }

    private val allowedExtensions = setOf(
        ".mp4", ".webm", ".mov", ".mkv", ".3gp", ".m4v",
        ".jpg", ".jpeg", ".png", ".webp", ".gif",
    )

    private fun fingerprintHash(value: String): String {
        val digest = MessageDigest.getInstance("SHA-256").digest(value.toByteArray())
        return digest.joinToString("") { "%02x".format(it) }.take(16)
    }
}
