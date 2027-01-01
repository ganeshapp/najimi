package app.gapp.najimi

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.MediaPlayer
import android.media.PlaybackParams
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import org.json.JSONObject
import java.io.File

/** Owns playback even when Flutter is suspended or detached. All commands and
 * MediaPlayer callbacks run on the main looper. Each mode has its own clock. */
class LessonService : Service() {
    companion object {
        private const val CHANNEL = "najimi_lessons"
        private const val NOTE = 107
        const val PROGRESS = "bookmarks"
        var instance: LessonService? = null
            private set
        private var last: Map<String, Any> = emptyMap()
        fun status(): Map<String, Any> = instance?.snapshot() ?: last
    }

    private val handler = Handler(Looper.getMainLooper())
    private lateinit var session: MediaSession
    private lateinit var audio: AudioManager
    private lateinit var focus: AudioFocusRequest
    private lateinit var notifications: NotificationManager
    private val attributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()
    private val noisy = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) = pause()
    }
    private var player: MediaPlayer? = null
    private var ticket = ""
    private var lesson = ""
    private var mode = ""
    private var title = ""
    private var revision = 0
    private var speed = 1f
    private var appliedSpeed = 1f
    private var from = 0
    private var until = 0
    private var duration = 0
    private var position = 0
    private var steps = intArrayOf()
    private var prepared = false
    private var playing = false
    private var wantsPlay = false
    private var seeking = false
    private var nextSeek: Int? = null
    private var completed = false
    private var message = ""
    private var active = false
    private var lastWritten = -1
    private var lastPlayed = 0L
    // Populated only while the foreground activity owns a reference clip.
    // A headset play command bypasses the activity, so stop the clip here too.
    var cancelPreview: (() -> Unit)? = null
    private val key: String get() = "$lesson::$mode"

    private fun snapshot(): Map<String, Any> {
        updatePosition()
        return mapOf(
            "ticket" to ticket, "id" to lesson, "mode" to mode,
            "revision" to revision,
            "active" to active, "playing" to (playing || (seeking && wantsPlay)),
            "completed" to completed, "lastPlayed" to lastPlayed,
            "loading" to (active && !prepared), "positionMs" to position,
            "durationMs" to duration, "speed" to speed.toDouble(), "error" to message,
        )
    }

    private fun updatePosition() {
        if (!active || !prepared || seeking) return
        val current = runCatching { player?.currentPosition }.getOrNull() ?: return
        if (current < 0) return
        position = (current - from).coerceIn(0, duration)
    }

    private val checkpoint = object : Runnable {
        override fun run() {
            if (!playing || !active) return
            save()
            handler.postDelayed(this, 5000)
        }
    }

    // Short modes share one AAC recording. Recheck near the boundary at the
    // current speed to keep the following chapter out of the session.
    private val endWindow = object : Runnable {
        override fun run() {
            if (!active || !playing || !prepared || seeking) return
            updatePosition()
            val left = duration - position
            if (left <= 0) finish(true)
            else handler.postDelayed(this, (left / speed).toLong().coerceIn(5, 500))
        }
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        notifications = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        notifications.createNotificationChannel(
            NotificationChannel(CHANNEL, "Lessons", NotificationManager.IMPORTANCE_LOW)
                .apply { setSound(null, null) }
        )
        audio = getSystemService(AUDIO_SERVICE) as AudioManager
        focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
            .setAudioAttributes(attributes)
            .setWillPauseWhenDucked(true)
            .setOnAudioFocusChangeListener({ change -> if (change < 0) pause() }, handler)
            .build()
        session = MediaSession(this, "Najimi").apply {
            setCallback(object : MediaSession.Callback() {
                override fun onPlay() = resume()
                override fun onPause() = pause()
                override fun onStop() = finish()
                override fun onFastForward() = jump(5000)
                override fun onRewind() = jump(-5000)
                override fun onSkipToNext() = jump(5000)
                override fun onSkipToPrevious() = jump(-5000)
                override fun onSeekTo(pos: Long) = seek(pos.coerceIn(0, Int.MAX_VALUE.toLong()).toInt())
            })
            isActive = true
        }
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(noisy, filter, RECEIVER_NOT_EXPORTED)
        else registerReceiver(noisy, filter)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            "start" -> startLesson(intent)
            "pause" -> pause()
            "resume" -> resume()
            "back5" -> jump(-5000)
            "forward5" -> jump(5000)
            "stop" -> finish()
        }
        if (!active) stopSelf(startId)
        return START_NOT_STICKY
    }

    private fun startLesson(intent: Intent) {
        cancelPreview?.invoke()
        save()
        releasePlayer()
        active = true
        completed = false
        wantsPlay = true
        message = ""
        ticket = intent.getStringExtra("ticket").orEmpty()
        lesson = intent.getStringExtra("id").orEmpty()
        mode = intent.getStringExtra("mode").orEmpty()
        title = intent.getStringExtra("title").orEmpty()
        revision = intent.getIntExtra("revision", 1)
        speed = intent.getFloatExtra("speed", 1f).coerceIn(0.5f, 1.5f)
        appliedSpeed = 1f
        from = intent.getIntExtra("startMs", 0)
        until = intent.getIntExtra("endMs", 0)
        duration = until - from
        steps = intent.getIntArrayExtra("steps") ?: intArrayOf()
        position = intent.getIntExtra("positionMs", 0).coerceIn(0, (duration - 1).coerceAtLeast(0))
        lastWritten = -1
        lastPlayed = 0L
        session.isActive = true
        try {
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(NOTE, notification(), ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else startForeground(NOTE, notification())
            require(lesson.isNotEmpty() && mode in listOf("guided", "rehearsal", "review"))
            require(from >= 0 && duration > 0 && steps.isNotEmpty())
            val file = File(intent.getStringExtra("path").orEmpty()).canonicalFile
            require(file.path.startsWith(filesDir.canonicalPath + "/lessons/") && file.isFile)
            val sound = MediaPlayer()
            player = sound
            sound.setAudioAttributes(attributes)
            sound.setWakeMode(applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
            sound.setDataSource(file.path)
            sound.setOnPreparedListener {
                if (it !== player || !active) return@setOnPreparedListener
                if (it.duration + 150 < until || from >= it.duration) {
                    fail("This recording is incomplete. Remove it and download the lesson again.")
                    return@setOnPreparedListener
                }
                prepared = true
                if (from + position > 0) seek(position)
                else if (wantsPlay) resume() else publish()
            }
            sound.setOnSeekCompleteListener {
                if (it !== player || !active) return@setOnSeekCompleteListener
                val next = nextSeek
                seeking = false
                nextSeek = null
                if (next != null) {
                    seek(next)
                } else {
                    save()
                    if (wantsPlay) resume() else publish()
                }
            }
            sound.setOnCompletionListener {
                if (it === player && active) finish(true)
            }
            sound.setOnErrorListener { source, _, _ ->
                if (source === player) fail("Couldn't play this recording. Try downloading it again.")
                true
            }
            sound.prepareAsync()
            publish()
        } catch (_: Exception) {
            fail("Couldn't open the lesson. Try downloading it again.")
        }
    }

    fun resume() {
        if (!active || playing) return
        cancelPreview?.invoke()
        wantsPlay = true
        if (!prepared || seeking) return
        val sound = player ?: return
        if (audio.requestAudioFocus(focus) != AudioManager.AUDIOFOCUS_REQUEST_GRANTED) {
            message = "Audio is busy. Tap play when you’re ready."
            wantsPlay = false
            publish()
            return
        }
        try {
            message = ""
            // On Android, changing the speed of a prepared player also starts
            // it. Avoid starting twice or rebuilding the audio path on resume.
            if (speed != appliedSpeed) {
                sound.playbackParams = PlaybackParams().setSpeed(speed).setPitch(1f)
                appliedSpeed = speed
            }
            if (!sound.isPlaying) sound.start()
            playing = true
            save()
            publish()
            handler.removeCallbacks(checkpoint)
            handler.postDelayed(checkpoint, 5000)
            scheduleEnd()
        } catch (_: Exception) {
            fail("Couldn't resume playback. Try playing the lesson again.")
        }
    }

    private fun scheduleEnd() {
        handler.removeCallbacks(endWindow)
        if (mode != "guided" && playing) handler.post(endWindow)
    }

    fun changeSpeed(value: Float) {
        val next = value.coerceIn(0.5f, 1.5f)
        // Applying playbackParams while paused would start playback.
        if (playing && !seeking && next != appliedSpeed) {
            player?.playbackParams = PlaybackParams().setSpeed(next).setPitch(1f)
            appliedSpeed = next
        }
        speed = next
        updatePosition()
        scheduleEnd()
        publish()
    }

    fun pause() {
        cancelPreview?.invoke()
        wantsPlay = false
        if (!active) return
        handler.removeCallbacks(endWindow)
        handler.removeCallbacks(checkpoint)
        if (playing && prepared) {
            try { player?.pause() }
            catch (_: IllegalStateException) { return fail("Couldn't pause the lesson. Try playing it again.") }
        }
        playing = false
        save()
        audio.abandonAudioFocusRequest(focus)
        publish()
    }

    fun jump(ms: Int) {
        updatePosition()
        seek(position + ms)
    }

    fun repeatPart() {
        updatePosition()
        seek(steps.lastOrNull { it <= position } ?: 0)
    }

    fun seek(ms: Int) {
        if (!active || duration <= 0) return
        val target = ms.coerceIn(0, duration - 1)
        handler.removeCallbacks(endWindow)
        handler.removeCallbacks(checkpoint)
        if (playing && prepared) player?.pause()
        playing = false
        position = target
        if (!prepared) return
        if (seeking) {
            nextSeek = target
        } else {
            seeking = true
            player?.seekTo((from + target).toLong(), MediaPlayer.SEEK_CLOSEST)
        }
        save()
        publish()
    }

    private fun save(done: Boolean = false) {
        if (!active || !prepared || duration <= 0) return
        if (done) position = duration else updatePosition()
        if (!done && lastWritten == position) return
        lastWritten = position
        lastPlayed = System.currentTimeMillis()
        val data = JSONObject(mapOf(
            "positionMs" to position,
            "durationMs" to duration,
            "revision" to revision,
            "completed" to done,
            "lastPlayed" to lastPlayed
        ))
        getSharedPreferences(PROGRESS, MODE_PRIVATE).edit().putString(key, data.toString()).apply()
    }

    private fun pending(action: String) = PendingIntent.getService(
        this, action.hashCode(), Intent(this, LessonService::class.java).setAction(action),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    private fun notification(): Notification {
        fun button(icon: Int, label: String, action: String): Notification.Action {
            val image = Icon.createWithResource(resources.getResourcePackageName(icon), icon)
            return Notification.Action.Builder(image, label, pending(action)).build()
        }
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java).setAction(Intent.ACTION_MAIN)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        session.setSessionActivity(open)
        return Notification.Builder(this, CHANNEL)
            .setContentTitle(title)
            .setContentText(when (mode) {
                "rehearsal" -> "Conversation rehearsal"
                "review" -> "Short review"
                else -> "Guided learning"
            })
            .setSmallIcon(R.drawable.ic_lesson)
            .setContentIntent(open)
            .setDeleteIntent(pending("stop"))
            .setOnlyAlertOnce(true)
            .setOngoing(playing)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(button(android.R.drawable.ic_media_rew, "Back 5 seconds", "back5"))
            .addAction(if (playing) button(android.R.drawable.ic_media_pause, "Pause", "pause")
                else button(android.R.drawable.ic_media_play, "Play", "resume"))
            .addAction(button(android.R.drawable.ic_media_ff, "Forward 5 seconds", "forward5"))
            .addAction(button(R.drawable.ic_stop, "Stop", "stop"))
            .setStyle(Notification.MediaStyle().setMediaSession(session.sessionToken).setShowActionsInCompactView(0, 1, 2))
            .build()
    }

    private fun publish() {
        if (!active) return
        val actions = PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or PlaybackState.ACTION_PLAY_PAUSE or PlaybackState.ACTION_STOP or
            PlaybackState.ACTION_REWIND or PlaybackState.ACTION_FAST_FORWARD or PlaybackState.ACTION_SKIP_TO_NEXT or
            PlaybackState.ACTION_SKIP_TO_PREVIOUS or PlaybackState.ACTION_SEEK_TO
        val state = when {
            playing -> PlaybackState.STATE_PLAYING
            !prepared || seeking -> PlaybackState.STATE_BUFFERING
            else -> PlaybackState.STATE_PAUSED
        }
        session.setMetadata(MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, title)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, "Najimi")
            .putLong(MediaMetadata.METADATA_KEY_DURATION, duration.toLong()).build())
        session.setPlaybackState(PlaybackState.Builder().setActions(actions)
            .setState(state, position.toLong(), if (playing) speed else 0f).build())
        notifications.notify(NOTE, notification())
    }

    private fun fail(error: String) {
        message = error
        finish()
    }

    private fun releasePlayer() {
        handler.removeCallbacks(endWindow)
        handler.removeCallbacks(checkpoint)
        prepared = false
        playing = false
        wantsPlay = false
        seeking = false
        nextSeek = null
        player?.release()
        player = null
        audio.abandonAudioFocusRequest(focus)
    }

    fun finish(done: Boolean = false) {
        if (!active) return
        cancelPreview?.invoke()
        save(done)
        active = false
        completed = done
        releasePlayer()
        last = snapshot()
        session.isActive = false
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onBind(intent: Intent?) = null

    override fun onTaskRemoved(rootIntent: Intent?) {
        // Keep intentional screen-off playback alive. A dismissed, already
        // paused lesson can be reconstructed entirely from its bookmark.
        if (!playing && !wantsPlay) finish()
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        cancelPreview = null
        save()
        active = false
        releasePlayer()
        last = snapshot()
        if (instance === this) instance = null
        session.release()
        unregisterReceiver(noisy)
        super.onDestroy()
    }
}
