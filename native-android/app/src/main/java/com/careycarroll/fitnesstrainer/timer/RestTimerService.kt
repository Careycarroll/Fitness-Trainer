package com.careycarroll.fitnesstrainer.timer

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.IBinder
import android.os.VibrationEffect
import android.os.Vibrator
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import androidx.core.app.NotificationCompat
import com.careycarroll.fitnesstrainer.MainActivity
import com.careycarroll.fitnesstrainer.data.db.AppDatabase
import com.careycarroll.fitnesstrainer.domain.TrainingDefaultsState
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import java.util.Locale

data class RestTimerState(
    val active: Boolean = false,
    val running: Boolean = false,
    val remainingSec: Int = 0,
    val label: String = "Rest"
)

class RestTimerService : Service(), TextToSpeech.OnInitListener {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var tickJob: Job? = null
    private var completeJob: Job? = null
    private var endMs: Long = 0L
    private var initialSec: Int = 90
    private var pausedRemainingSec: Int = 0
    private var currentLabel: String = "Rest"
    private var lastSpokenSec: Int = -1
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private val pendingQueue = mutableListOf<Pair<String, Boolean>>()
    private val activeUtterances = mutableMapOf<String, Pair<AudioManager?, AudioFocusRequest?>>()
    private var stopWhenDone = false
    private var audioPrefs = TrainingDefaultsState()
    private var prefsLoaded = false
    private val json = Json { ignoreUnknownKeys = true }

    override fun onCreate() {
        super.onCreate()
        createChannel()
        tts = TextToSpeech(this, this)
    }

    override fun onInit(status: Int) {
        if (status == TextToSpeech.SUCCESS) {
            tts?.language = Locale.US
            tts?.setSpeechRate(1.05f)
            tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {}
                override fun onDone(utteranceId: String?) {
                    scope.launch { finishUtterance(utteranceId) }
                }
                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) {
                    scope.launch { finishUtterance(utteranceId) }
                }
                override fun onError(utteranceId: String?, errorCode: Int) {
                    scope.launch { finishUtterance(utteranceId) }
                }
                override fun onStop(utteranceId: String?, interrupted: Boolean) {
                    scope.launch { finishUtterance(utteranceId) }
                }
            })
            ttsReady = true
            applyTtsAudioAttributes()
            if (pendingQueue.isNotEmpty()) {
                val queued = pendingQueue.toList()
                pendingQueue.clear()
                queued.forEachIndexed { idx, (text, flush) ->
                    speakText(text, flush = if (idx == 0) flush else false)
                }
            }
        }
    }

    private fun finishUtterance(utteranceId: String?) {
        if (utteranceId != null) {
            val pair = activeUtterances.remove(utteranceId)
            pair?.let { (am, req) ->
                if (req != null) am?.abandonAudioFocusRequest(req)
            }
        }
        if (stopWhenDone && activeUtterances.isEmpty() && !_state.value.active) {
            completeJob?.cancel()
            stopSelf()
        }
    }

    private fun buildAudioAttributes(overrideDnd: Boolean): AudioAttributes {
        val usage = if (overrideDnd) AudioAttributes.USAGE_ALARM else AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE
        return AudioAttributes.Builder()
            .setUsage(usage)
            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
            .build()
    }

    private fun applyTtsAudioAttributes() {
        tts?.setAudioAttributes(buildAudioAttributes(audioPrefs.overrideDndAudio))
    }

    private suspend fun refreshAudioPrefs() {
        val raw = withContext(Dispatchers.IO) {
            runCatching { AppDatabase.getInstance(this@RestTimerService).settingsDao().get("training_defaults") }.getOrNull()
        }
        audioPrefs = raw?.let { runCatching { json.decodeFromString<TrainingDefaultsState>(it) }.getOrNull() }
            ?: TrainingDefaultsState()
        prefsLoaded = true
        applyTtsAudioAttributes()
    }

    private fun speakText(text: String, flush: Boolean = true) {
        if (!audioPrefs.voiceCuesEnabled || text.isBlank()) return
        if (!ttsReady) {
            pendingQueue.add(text to flush)
            return
        }
        val am = getSystemService(AudioManager::class.java)
        val attrs = buildAudioAttributes(audioPrefs.overrideDndAudio)
        val focusReq = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(attrs)
            .build()
        am?.requestAudioFocus(focusReq)
        tts?.setAudioAttributes(attrs)
        val uttId = "cue_${System.nanoTime()}"
        activeUtterances[uttId] = am to focusReq
        val queueMode = if (flush) TextToSpeech.QUEUE_FLUSH else TextToSpeech.QUEUE_ADD
        val res = tts?.speak(text, queueMode, null, uttId)
        if (res != TextToSpeech.SUCCESS) {
            finishUtterance(uttId)
        } else {
            // Safety fallback in case TTS engine never invokes UtteranceProgressListener
            scope.launch {
                delay(10_000L)
                if (uttId in activeUtterances) finishUtterance(uttId)
            }
        }
    }

    private fun playBuzzer(high: Boolean = true, durationMs: Int = 220) {
        if (!audioPrefs.buzzerEnabled) return
        val stream = if (audioPrefs.overrideDndAudio) AudioManager.STREAM_ALARM else AudioManager.STREAM_MUSIC
        val tone = if (high) ToneGenerator.TONE_PROP_BEEP2 else ToneGenerator.TONE_PROP_BEEP
        runCatching {
            val tg = ToneGenerator(stream, 95)
            tg.startTone(tone, durationMs)
            scope.launch {
                delay(durationMs + 120L)
                runCatching { tg.release() }
            }
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                completeJob?.cancel()
                stopWhenDone = false
                val sec = (intent.getIntExtra(EXTRA_SECONDS, 90)).coerceAtLeast(1)
                initialSec = sec
                lastSpokenSec = -1
                currentLabel = intent.getStringExtra(EXTRA_LABEL) ?: "Rest"
                endMs = System.currentTimeMillis() + sec * 1000L
                pausedRemainingSec = sec
                _state.value = RestTimerState(active = true, running = true, remainingSec = sec, label = currentLabel)
                startForeground(NOTIF_ID, buildNotification(_state.value))
                scope.launch { refreshAudioPrefs() }
                startTicker()
            }
            ACTION_SPEAK -> {
                val text = intent.getStringExtra(EXTRA_LABEL).orEmpty()
                val buzz = intent.getBooleanExtra(EXTRA_BUZZ, false)
                val flush = intent.getBooleanExtra(EXTRA_FLUSH, true)
                scope.launch {
                    refreshAudioPrefs()
                    if (buzz) playBuzzer(high = text.isNotBlank(), durationMs = if (text.isBlank()) 90 else 180)
                    if (text.isNotBlank()) speakText(text, flush = flush)
                    if (!_state.value.active) {
                        stopWhenDone = true
                        if (activeUtterances.isEmpty() && pendingQueue.isEmpty()) {
                            delay(1200L)
                            if (!_state.value.active && activeUtterances.isEmpty() && pendingQueue.isEmpty()) {
                                stopSelf()
                            }
                        }
                    }
                }
            }
            ACTION_ADJUST -> {
                val delta = intent.getIntExtra(EXTRA_DELTA, 0)
                val cur = _state.value
                if (cur.active) {
                    if (cur.running) {
                        endMs = maxOf(System.currentTimeMillis(), endMs + delta * 1000L)
                        val rem = ((endMs - System.currentTimeMillis() + 999L) / 1000L).toInt().coerceAtLeast(0)
                        _state.value = cur.copy(remainingSec = rem)
                    } else {
                        pausedRemainingSec = (pausedRemainingSec + delta).coerceAtLeast(0)
                        _state.value = cur.copy(remainingSec = pausedRemainingSec)
                    }
                    updateNotification()
                }
            }
            ACTION_TOGGLE -> {
                val cur = _state.value
                if (cur.active) {
                    if (cur.running) {
                        pausedRemainingSec = ((endMs - System.currentTimeMillis() + 999L) / 1000L).toInt().coerceAtLeast(0)
                        tickJob?.cancel()
                        _state.value = cur.copy(running = false, remainingSec = pausedRemainingSec)
                    } else {
                        endMs = System.currentTimeMillis() + pausedRemainingSec * 1000L
                        _state.value = cur.copy(running = true, remainingSec = pausedRemainingSec)
                        startTicker()
                    }
                    updateNotification()
                }
            }
            ACTION_SKIP -> {
                stopTimer()
            }
        }
        return START_NOT_STICKY
    }

    private fun startTicker() {
        tickJob?.cancel()
        tickJob = scope.launch {
            while (_state.value.active && _state.value.running) {
                val rem = ((endMs - System.currentTimeMillis() + 999L) / 1000L).toInt().coerceAtLeast(0)
                _state.value = _state.value.copy(remainingSec = rem)
                updateNotification()
                if (rem <= 0) {
                    onTimerComplete()
                    break
                }
                if (rem != lastSpokenSec) {
                    lastSpokenSec = rem
                    when {
                        rem == 10 && initialSec >= 15 -> speakText("10 seconds", flush = false)
                        rem in 1..3 -> {
                            playBuzzer(high = false, durationMs = 90)
                            speakText(rem.toString(), flush = false)
                        }
                    }
                }
                delay(250L)
            }
        }
    }

    private fun onTimerComplete() {
        tickJob?.cancel()
        val vib = getSystemService(Vibrator::class.java)
        vib?.vibrate(VibrationEffect.createOneShot(350L, VibrationEffect.DEFAULT_AMPLITUDE))
        playBuzzer()
        speakText("Rest complete")
        _state.value = RestTimerState()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopWhenDone = true
        completeJob?.cancel()
        completeJob = scope.launch {
            delay(10_000L)
            if (!_state.value.active) stopSelf()
        }
        if (activeUtterances.isEmpty() && pendingQueue.isEmpty()) {
            completeJob?.cancel()
            stopSelf()
        }
    }

    private fun stopTimer() {
        completeJob?.cancel()
        tickJob?.cancel()
        _state.value = RestTimerState()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun updateNotification() {
        val mgr = getSystemService(NotificationManager::class.java)
        mgr?.notify(NOTIF_ID, buildNotification(_state.value))
    }

    private fun buildNotification(st: RestTimerState) =
        NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(st.label)
            .setContentText(formatClock(st.remainingSec))
            .setOngoing(st.running)
            .setOnlyAlertOnce(true)
            .setContentIntent(
                PendingIntent.getActivity(
                    this, 0,
                    Intent(this, MainActivity::class.java),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
                )
            )
            .addAction(0, "-15s", actionIntent(ACTION_ADJUST, -15, 1))
            .addAction(0, "+15s", actionIntent(ACTION_ADJUST, 15, 2))
            .addAction(0, if (st.running) "Pause" else "Resume", actionIntent(ACTION_TOGGLE, 0, 3))
            .addAction(0, "Skip", actionIntent(ACTION_SKIP, 0, 4))
            .build()

    private fun actionIntent(action: String, delta: Int, reqCode: Int): PendingIntent {
        val i = Intent(this, RestTimerService::class.java).apply {
            this.action = action
            putExtra(EXTRA_DELTA, delta)
        }
        return PendingIntent.getService(
            this, reqCode, i,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
    }

    private fun createChannel() {
        val mgr = getSystemService(NotificationManager::class.java)
        val ch = NotificationChannel(CHANNEL_ID, "Rest Timer", NotificationManager.IMPORTANCE_LOW)
        mgr?.createNotificationChannel(ch)
    }

    private fun formatClock(sec: Int): String = "%02d:%02d".format(sec / 60, sec % 60)

    override fun onDestroy() {
        completeJob?.cancel()
        tickJob?.cancel()
        tts?.shutdown()
        scope.cancel()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        private const val CHANNEL_ID = "rest_timer_channel"
        private const val NOTIF_ID = 4102
        const val ACTION_START = "com.careycarroll.fitnesstrainer.timer.START"
        const val ACTION_ADJUST = "com.careycarroll.fitnesstrainer.timer.ADJUST"
        const val ACTION_TOGGLE = "com.careycarroll.fitnesstrainer.timer.TOGGLE"
        const val ACTION_SKIP = "com.careycarroll.fitnesstrainer.timer.SKIP"
        const val ACTION_SPEAK = "com.careycarroll.fitnesstrainer.timer.SPEAK"
        const val EXTRA_SECONDS = "seconds"
        const val EXTRA_LABEL = "label"
        const val EXTRA_DELTA = "delta"
        const val EXTRA_BUZZ = "buzz"
        const val EXTRA_FLUSH = "flush"

        private val _state = MutableStateFlow(RestTimerState())
        val state: StateFlow<RestTimerState> = _state.asStateFlow()

        fun start(context: Context, seconds: Int, label: String) {
            val i = Intent(context, RestTimerService::class.java).apply {
                action = ACTION_START
                putExtra(EXTRA_SECONDS, seconds)
                putExtra(EXTRA_LABEL, label)
            }
            context.startForegroundService(i)
        }

        fun adjust(context: Context, deltaSec: Int) {
            context.startService(Intent(context, RestTimerService::class.java).apply {
                action = ACTION_ADJUST
                putExtra(EXTRA_DELTA, deltaSec)
            })
        }

        fun toggle(context: Context) {
            context.startService(Intent(context, RestTimerService::class.java).apply {
                action = ACTION_TOGGLE
            })
        }

        fun skip(context: Context) {
            context.startService(Intent(context, RestTimerService::class.java).apply {
                action = ACTION_SKIP
            })
        }

        fun speakCue(context: Context, text: String, buzz: Boolean = false, flush: Boolean = true) {
            context.startService(Intent(context, RestTimerService::class.java).apply {
                action = ACTION_SPEAK
                putExtra(EXTRA_LABEL, text)
                putExtra(EXTRA_BUZZ, buzz)
                putExtra(EXTRA_FLUSH, flush)
            })
        }
    }
}
