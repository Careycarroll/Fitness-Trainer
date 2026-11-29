package com.careycarroll.fitnesstrainer.timer

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.IBinder
import android.os.VibrationEffect
import android.os.Vibrator
import android.speech.tts.TextToSpeech
import androidx.core.app.NotificationCompat
import com.careycarroll.fitnesstrainer.MainActivity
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
    private var endMs: Long = 0L
    private var pausedRemainingSec: Int = 0
    private var currentLabel: String = "Rest"
    private var tts: TextToSpeech? = null
    private var ttsReady = false

    override fun onCreate() {
        super.onCreate()
        createChannel()
        tts = TextToSpeech(this, this)
    }

    override fun onInit(status: Int) {
        if (status == TextToSpeech.SUCCESS) {
            tts?.language = Locale.US
            ttsReady = true
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                val sec = (intent.getIntExtra(EXTRA_SECONDS, 90)).coerceAtLeast(1)
                currentLabel = intent.getStringExtra(EXTRA_LABEL) ?: "Rest"
                endMs = System.currentTimeMillis() + sec * 1000L
                pausedRemainingSec = sec
                _state.value = RestTimerState(active = true, running = true, remainingSec = sec, label = currentLabel)
                startForeground(NOTIF_ID, buildNotification(_state.value))
                startTicker()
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
                delay(500L)
            }
        }
    }

    private fun onTimerComplete() {
        val vib = getSystemService(Vibrator::class.java)
        vib?.vibrate(VibrationEffect.createOneShot(350L, VibrationEffect.DEFAULT_AMPLITUDE))
        if (ttsReady) {
            tts?.speak("Rest complete", TextToSpeech.QUEUE_FLUSH, null, "rest_done")
        }
        stopTimer()
    }

    private fun stopTimer() {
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
        const val EXTRA_SECONDS = "seconds"
        const val EXTRA_LABEL = "label"
        const val EXTRA_DELTA = "delta"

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
    }
}
