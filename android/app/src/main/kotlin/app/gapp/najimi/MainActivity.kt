package app.gapp.najimi

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.PlaybackParams
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterActivity() {
    private val files = Executors.newSingleThreadExecutor()
    private var preview: MediaPlayer? = null
    private var previewResult: MethodChannel.Result? = null
    private var previewFocus: AudioFocusRequest? = null
    private val cancelPreview: () -> Unit = { endPreview() }
    private val noisy = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) = endPreview()
    }
    private val audioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()
    private var selected: Import? = null
    private var operation: AtomicBoolean? = null

    private class Import(
        val target: File,
        val bytes: Long,
        val callback: MethodChannel.Result
    )

    private fun privateFile(path: String?): File {
        val file = File(requireNotNull(path)).canonicalFile
        require(file.path.startsWith(filesDir.canonicalPath + "/lessons/"))
        return file
    }

    private fun audio(path: String?): File = privateFile(path).apply {
        require(isFile && extension == "m4a")
    }

    private fun endPreview(error: String? = null) {
        LessonService.instance?.let { if (it.cancelPreview === cancelPreview) it.cancelPreview = null }
        val pending = previewResult
        previewResult = null
        val previous = preview
        preview = null
        previous?.release()
        previewFocus?.let { (getSystemService(AUDIO_SERVICE) as AudioManager).abandonAudioFocusRequest(it) }
        previewFocus = null
        if (error == null) pending?.success(null)
        else pending?.error("REFERENCE", error, null)
    }

    private fun playReference(source: File, speed: Float, result: MethodChannel.Result) {
        LessonService.instance?.pause()
        endPreview()
        previewResult = result
        LessonService.instance?.cancelPreview = cancelPreview
        val focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            .setAudioAttributes(audioAttributes)
            .setOnAudioFocusChangeListener { change ->
                if (change < 0) runOnUiThread { if (previewResult === result) endPreview() }
            }.build()
        previewFocus = focus
        val manager = getSystemService(AUDIO_SERVICE) as AudioManager
        if (manager.requestAudioFocus(focus) != AudioManager.AUDIOFOCUS_REQUEST_GRANTED) {
            endPreview("Audio is busy. Try again in a moment.")
            return
        }
        val clip = MediaPlayer()
        preview = clip
        clip.setAudioAttributes(audioAttributes)
        clip.setDataSource(source.path)
        clip.setOnPreparedListener {
            if (it !== preview) return@setOnPreparedListener
            try {
                if (speed != 1f) {
                    it.playbackParams = PlaybackParams().setSpeed(speed.coerceIn(0.5f, 1.5f)).setPitch(1f)
                }
                if (!it.isPlaying) it.start()
            } catch (_: Exception) {
                endPreview("Couldn't play this example.")
            }
        }
        clip.setOnCompletionListener { if (it === preview) endPreview() }
        clip.setOnErrorListener { sourcePlayer, _, _ ->
            if (sourcePlayer === preview) endPreview("Couldn't play this example.")
            true
        }
        clip.prepareAsync()
    }

    private fun launch(call: MethodCall, result: MethodChannel.Result) {
        val source = audio(call.argument("path"))
        val starts = call.argument<List<Int>>("steps")!!.toIntArray()
        require(starts.size in 1..10000)
        endPreview()
        // Keep the service intent small even for a full 30 minute transcript.
        val intent = Intent(this, LessonService::class.java).setAction("start")
            .putExtra("path", source.path)
            .putExtra("steps", starts)
            .putExtra("speed", call.argument<Double>("speed")!!.toFloat())
        for (field in listOf("id", "mode", "title", "ticket")) {
            intent.putExtra(field, call.argument<String>(field)!!)
        }
        for (field in listOf("revision", "startMs", "endMs", "positionMs")) {
            intent.putExtra(field, call.argument<Int>(field)!!)
        }
        startForegroundService(intent)
        result.success(null)
    }

    private fun choose(call: MethodCall, result: MethodChannel.Result) {
        require(selected == null && operation == null)
        val request = Import(privateFile(call.argument("path")), call.argument<Number>("size")!!.toLong(), result)
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf(
                "application/zip", "application/x-zip-compressed", "application/octet-stream"
            ))
        }
        selected = request
        try {
            startActivityForResult(intent, PICK_ZIP)
        } catch (e: Exception) {
            selected = null
            throw e
        }
    }

    private fun fileTask(callback: MethodChannel.Result, block: (AtomicBoolean) -> Unit) {
        require(operation == null)
        val cancelled = AtomicBoolean(false)
        operation = cancelled
        files.execute {
            val success = try {
                block(cancelled)
                true
            } catch (_: Exception) { false }
            runOnUiThread {
                operation = null
                when {
                    cancelled.get() -> callback.success(false)
                    success -> callback.success(true)
                    else -> callback.error("ARCHIVE", "Check the lesson ZIP and your free space.", null)
                }
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK_ZIP) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val request = selected ?: return
        selected = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null || uri.scheme != "content") {
            request.callback.success(false)
            return
        }
        fileTask(request.callback) { cancelled ->
            requireNotNull(contentResolver.openInputStream(uri)).buffered().use { input ->
                LessonFiles.copyExact(input, request.target, request.bytes, cancelled::get)
            }
        }
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "in.gapp.najimi/player")
            .setMethodCallHandler { call, result ->
                val service = LessonService.instance
                try {
                    when (call.method) {
                        "start" -> launch(call, result)
                        "status" -> result.success(LessonService.status())
                        "bookmarks" -> {
                            val progress = getSharedPreferences(LessonService.PROGRESS, MODE_PRIVATE)
                            result.success(progress.all.mapNotNull { (key, value) ->
                                try {
                                    val entry = JSONObject(value as String)
                                    key to entry.keys().asSequence().associateWith { entry.get(it) }
                                } catch (_: Exception) { null }
                            }.toMap())
                        }
                        "playReference" -> playReference(
                            audio(call.argument("path")), call.argument<Double>("speed")!!.toFloat(), result
                        )
                        "import" -> choose(call, result)
                        "unpack" -> {
                            val archive = privateFile(call.argument("path"))
                            val target = privateFile(call.argument("destination"))
                            val names = call.argument<Map<String, Number>>("files")!!
                            fileTask(result) { cancelled ->
                                LessonFiles.unpack(archive, target, names, cancelled::get)
                            }
                        }
                        "cancel" -> {
                            operation?.set(true)
                            selected?.callback?.success(false)
                            selected = null
                            result.success(null)
                        }
                        else -> {
                            if (call.method != "speed") endPreview()
                            when (call.method) {
                                "pause" -> service?.pause()
                                "resume" -> service?.resume()
                                "stop" -> {
                                    service?.finish()
                                    // A foreground start may still be queued.
                                    stopService(Intent(this, LessonService::class.java))
                                }
                                "seek" -> service?.seek(call.argument<Int>("ms")!!)
                                "jump" -> service?.jump(call.argument<Int>("ms")!!)
                                "repeat" -> service?.repeatPart()
                                "speed" -> service?.changeSpeed(call.argument<Double>("speed")!!.toFloat())
                                "stopReference" -> Unit
                                else -> return@setMethodCallHandler result.notImplemented()
                            }
                            result.success(null)
                        }
                    }
                } catch (_: Exception) {
                    if (previewResult === result) endPreview("Couldn't play this example.")
                    else result.error("DEVICE", "Couldn't complete this action.", null)
                }
            }
    }

    override fun onStart() {
        super.onStart()
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(noisy, filter, RECEIVER_NOT_EXPORTED)
        else registerReceiver(noisy, filter)
    }

    override fun onStop() {
        unregisterReceiver(noisy)
        endPreview()
        super.onStop()
    }

    override fun onDestroy() {
        endPreview()
        operation?.set(true)
        files.shutdown()
        super.onDestroy()
    }

    companion object {
        private const val PICK_ZIP = 7172
    }
}
