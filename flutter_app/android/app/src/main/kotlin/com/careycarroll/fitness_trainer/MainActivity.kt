package com.careycarroll.fitness_trainer

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.ToneGenerator
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.DocumentsContract
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.view.KeyEvent
import android.view.WindowManager
import com.careycarroll.fitness_trainer.reminders.ReminderScheduler
import com.careycarroll.fitness_trainer.widgets.BodyweightWidgetProvider
import com.careycarroll.fitness_trainer.widgets.TodayMacrosWidgetProvider
import com.careycarroll.fitness_trainer.widgets.TodayWorkoutWidgetProvider
import com.careycarroll.fitness_trainer.widgets.VolumeLandmarksWidgetProvider
import com.careycarroll.fitness_trainer.widgets.WeeklyProgressWidgetProvider
import com.careycarroll.fitness_trainer.widgets.WidgetSnapshotStore
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.UUID
import java.util.concurrent.Executors

class MainActivity : FlutterFragmentActivity(), TextToSpeech.OnInitListener {
    companion object {
        private const val CHANNEL = "com.careycarroll.fitness_trainer/auto_backup"
        private const val AUDIO_CHANNEL = "com.careycarroll.fitness_trainer/audio_cues"
        private const val GYM_HUD_CHANNEL = "com.careycarroll.fitness_trainer/gym_hud"
        private const val HOME_WIDGET_CHANNEL = "com.careycarroll.fitness_trainer/home_widget"
        private const val REMINDERS_CHANNEL = "com.careycarroll.fitness_trainer/reminders"
        private const val REQ_PICK_BACKUP_FOLDER = 4107
        private const val REQ_POST_NOTIFICATIONS = 4108
        private const val CHANNEL_ONGOING_ID = "timer_ongoing"
        private const val CHANNEL_ALERT_ID = "timer_alerts"
        private const val NOTIF_ONGOING_ID = 9001
        private const val NOTIF_ALERT_ID = 9002
    }

    private var pendingPickResult: MethodChannel.Result? = null
    private var pendingNotifPermResult: MethodChannel.Result? = null
    private val ioExecutor = Executors.newSingleThreadExecutor()

    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private val pendingSpeech = mutableListOf<Triple<String, Boolean, Float>>()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val focusLock = Any()
    private var focusRefCount = 0
    private var sharedFocusRequest: AudioFocusRequest? = null
    private val inFlightUtterances = mutableSetOf<String>()
    private val focusSafetyTimeout = Runnable { releaseAllAudioFocus() }
    private var toneGenerator: ToneGenerator? = null
    private var audioChannel: MethodChannel? = null
    private var gymHudChannel: MethodChannel? = null
    private var homeWidgetChannel: MethodChannel? = null
    private var remindersChannel: MethodChannel? = null
    private var pendingWidgetAction: Map<String, String?>? = null
    private var volumeKeyCaptureEnabled = false
    private val timerActionReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            val action = intent?.getStringExtra(TimerForegroundService.EXTRA_ACTION) ?: return
            mainHandler.post {
                audioChannel?.invokeMethod("onTimerNotificationAction", action)
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        extractWidgetAction(intent)?.let { pendingWidgetAction = it }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val actionMap = extractWidgetAction(intent) ?: return
        val ch = homeWidgetChannel
        if (ch != null) {
            mainHandler.post { ch.invokeMethod("onWidgetAction", actionMap) }
        } else {
            pendingWidgetAction = actionMap
        }
    }

    private fun extractWidgetAction(intent: Intent?): Map<String, String?>? {
        val action = intent?.getStringExtra(WidgetSnapshotStore.EXTRA_WIDGET_ACTION)
        if (action.isNullOrBlank()) return null
        val map = mapOf(
            "action" to action,
            "sessionId" to intent.getStringExtra(WidgetSnapshotStore.EXTRA_SESSION_ID),
            "isoDate" to intent.getStringExtra(WidgetSnapshotStore.EXTRA_ISO_DATE),
        )
        intent.removeExtra(WidgetSnapshotStore.EXTRA_WIDGET_ACTION)
        intent.removeExtra(WidgetSnapshotStore.EXTRA_SESSION_ID)
        intent.removeExtra(WidgetSnapshotStore.EXTRA_ISO_DATE)
        return map
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ensureNotificationChannels()
        initTts()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickBackupFolder" -> {
                        if (pendingPickResult != null) {
                            result.error("BUSY", "Folder picker already open", null)
                            return@setMethodCallHandler
                        }
                        pendingPickResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PREFIX_URI_PERMISSION
                            )
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQ_PICK_BACKUP_FOLDER)
                    }

                    "writeBackupFile" -> {
                        val treeUriStr = call.argument<String>("treeUri")
                        val fileName = call.argument<String>("fileName")
                        val content = call.argument<String>("content")
                        if (treeUriStr.isNullOrBlank() || fileName.isNullOrBlank() || content == null) {
                            result.error("INVALID_ARGS", "Missing treeUri, fileName, or content", null)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            try {
                                val treeUri = Uri.parse(treeUriStr)
                                val treeDocId = DocumentsContract.getTreeDocumentId(treeUri)
                                val parentUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, treeDocId)
                                val existingUri = findChildDocument(treeUri, treeDocId, fileName)
                                val docUri = existingUri ?: DocumentsContract.createDocument(
                                    contentResolver,
                                    parentUri,
                                    "application/json",
                                    fileName
                                ) ?: throw IllegalStateException("Failed to create backup document")

                                contentResolver.openOutputStream(docUri, "wt")?.use { out ->
                                    out.write(content.toByteArray(Charsets.UTF_8))
                                    out.flush()
                                } ?: throw IllegalStateException("Failed to open output stream")

                                runOnUiThread { result.success(true) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("WRITE_FAILED", e.message, null) }
                            }
                        }
                    }

                    "pruneOldBackups" -> {
                        val treeUriStr = call.argument<String>("treeUri")
                        val prefix = call.argument<String>("prefix") ?: "fitness_trainer_backup_"
                        val keepCount = call.argument<Int>("keepCount") ?: 0
                        if (treeUriStr.isNullOrBlank() || keepCount <= 0) {
                            result.success(0)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            try {
                                val treeUri = Uri.parse(treeUriStr)
                                val treeDocId = DocumentsContract.getTreeDocumentId(treeUri)
                                val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, treeDocId)
                                val matches = mutableListOf<Pair<String, String>>()
                                contentResolver.query(
                                    childrenUri,
                                    arrayOf(
                                        DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                                        DocumentsContract.Document.COLUMN_DISPLAY_NAME
                                    ),
                                    null,
                                    null,
                                    null
                                )?.use { cursor ->
                                    while (cursor.moveToNext()) {
                                        val docId = cursor.getString(0)
                                        val name = cursor.getString(1) ?: continue
                                        if (name.startsWith(prefix) && name.endsWith(".json")) {
                                            matches.add(name to docId)
                                        }
                                    }
                                }
                                val sorted = matches.sortedByDescending { it.first }
                                var deleted = 0
                                if (sorted.size > keepCount) {
                                    for ((_, docId) in sorted.subList(keepCount, sorted.size)) {
                                        val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                                        if (DocumentsContract.deleteDocument(contentResolver, docUri)) {
                                            deleted++
                                        }
                                    }
                                }
                                runOnUiThread { result.success(deleted) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("PRUNE_FAILED", e.message, null) }
                            }
                        }
                    }

                    "listFolderFiles" -> {
                        val treeUriStr = call.argument<String>("treeUri")
                        val prefix = call.argument<String>("prefix") ?: ""
                        if (treeUriStr.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing treeUri", null)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            try {
                                val treeUri = Uri.parse(treeUriStr)
                                val treeDocId = DocumentsContract.getTreeDocumentId(treeUri)
                                val childrenUri =
                                    DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, treeDocId)
                                val files = mutableListOf<String>()
                                contentResolver.query(
                                    childrenUri,
                                    arrayOf(
                                        DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                                        DocumentsContract.Document.COLUMN_DISPLAY_NAME
                                    ),
                                    null,
                                    null,
                                    null
                                )?.use { cursor ->
                                    while (cursor.moveToNext()) {
                                        val name = cursor.getString(1) ?: continue
                                        if (name.startsWith(prefix) && name.endsWith(".json")) {
                                            files.add(name)
                                        }
                                    }
                                }
                                runOnUiThread { result.success(files.sorted()) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("LIST_FAILED", e.message, null) }
                            }
                        }
                    }

                    "readFolderFile" -> {
                        val treeUriStr = call.argument<String>("treeUri")
                        val fileName = call.argument<String>("fileName")
                        if (treeUriStr.isNullOrBlank() || fileName.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing treeUri or fileName", null)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            try {
                                val treeUri = Uri.parse(treeUriStr)
                                val treeDocId = DocumentsContract.getTreeDocumentId(treeUri)
                                val docUri = findChildDocument(treeUri, treeDocId, fileName)
                                if (docUri == null) {
                                    runOnUiThread { result.success(null) }
                                    return@execute
                                }
                                val content = contentResolver.openInputStream(docUri)?.use { input ->
                                    input.bufferedReader(Charsets.UTF_8).readText()
                                }
                                runOnUiThread { result.success(content) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("READ_FAILED", e.message, null) }
                            }
                        }
                    }

                    else -> result.notImplemented()
                }
            }

        val timerFilter = IntentFilter(TimerForegroundService.BROADCAST_TIMER_ACTION)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(timerActionReceiver, timerFilter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(timerActionReceiver, timerFilter)
        }

        audioChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUDIO_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "speak" -> {
                        val text = call.argument<String>("text") ?: ""
                        val flush = call.argument<Boolean>("flush") ?: false
                        val buzz = call.argument<Boolean>("buzz") ?: false
                        val rate = (call.argument<Double>("rate") ?: 1.05).toFloat()
                        if (buzz) playBeepAndBuzz()
                        if (text.isNotBlank()) speakText(text, flush, rate)
                        result.success(null)
                    }

                    "stopSpeech" -> {
                        tts?.stop()
                        synchronized(focusLock) {
                            inFlightUtterances.clear()
                        }
                        releaseAllAudioFocus()
                        result.success(null)
                    }

                    "showOngoingTimerNotification" -> {
                        val title = call.argument<String>("title") ?: "Timer"
                        val body = call.argument<String>("body") ?: ""
                        val remainingSec = call.argument<Int>("remainingSec") ?: 0
                        val isRunning = call.argument<Boolean>("isRunning") ?: true
                        showOngoingNotification(title, body, remainingSec, isRunning)
                        result.success(null)
                    }

                    "showAlertNotification" -> {
                        val title = call.argument<String>("title") ?: "Timer Complete"
                        val body = call.argument<String>("body") ?: ""
                        showAlertNotification(title, body)
                        result.success(null)
                    }

                    "clearTimerNotification" -> {
                        stopTimerForegroundService()
                        result.success(null)
                    }

                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                            result.success(true)
                        } else if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
                            result.success(true)
                        } else {
                            pendingNotifPermResult = result
                            requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQ_POST_NOTIFICATIONS
                            )
                        }
                    }

                    else -> result.notImplemented()
                }
            }
        }

        gymHudChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, GYM_HUD_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "setKeepScreenOn" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        runOnUiThread {
                            if (enabled) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            }
                        }
                        result.success(null)
                    }

                    "setVolumeKeyCapture" -> {
                        volumeKeyCaptureEnabled = call.argument<Boolean>("enabled") ?: false
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
        }

        homeWidgetChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, HOME_WIDGET_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateSnapshot" -> {
                        val json = call.argument<String>("json")
                        if (json.isNullOrBlank()) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        WidgetSnapshotStore.saveSnapshot(applicationContext, json)
                        WidgetSnapshotStore.updateAllWidgets(applicationContext)
                        result.success(null)
                    }

                    "getInitialAction" -> {
                        val action = pendingWidgetAction
                        pendingWidgetAction = null
                        result.success(action)
                    }

                    "canPinWidgets" -> {
                        val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            AppWidgetManager.getInstance(applicationContext).isRequestPinAppWidgetSupported
                        result.success(supported)
                    }

                    "requestPinWidget" -> {
                        val type = call.argument<String>("widgetType") ?: ""
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val mgr = AppWidgetManager.getInstance(applicationContext)
                        if (!mgr.isRequestPinAppWidgetSupported) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val cls = when (type) {
                            "today_workout" -> TodayWorkoutWidgetProvider::class.java
                            "weekly_progress" -> WeeklyProgressWidgetProvider::class.java
                            "today_macros" -> TodayMacrosWidgetProvider::class.java
                            "volume_landmarks" -> VolumeLandmarksWidgetProvider::class.java
                            "bodyweight" -> BodyweightWidgetProvider::class.java
                            else -> null
                        }
                        if (cls == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val pinned = mgr.requestPinAppWidget(ComponentName(applicationContext, cls), null, null)
                        result.success(pinned)
                    }

                    else -> result.notImplemented()
                }
            }
        }

        remindersChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, REMINDERS_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "scheduleReminders" -> {
                        val json = call.argument<String>("json")
                        if (json.isNullOrBlank()) {
                            ReminderScheduler.cancelAll(applicationContext)
                        } else {
                            ReminderScheduler.scheduleFromJson(applicationContext, json)
                        }
                        result.success(null)
                    }

                    "cancelAll" -> {
                        ReminderScheduler.cancelAll(applicationContext)
                        result.success(null)
                    }

                    "sendTestReminder" -> {
                        result.success(ReminderScheduler.postTestReminder(applicationContext))
                    }

                    "hasNotificationPermission" -> {
                        result.success(ReminderScheduler.canPostNotifications(applicationContext))
                    }

                    "openNotificationSettings" -> {
                        val opened = try {
                            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                }
                            } else {
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                    data = Uri.fromParts("package", packageName, null)
                                }
                            }
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            true
                        } catch (_: Exception) {
                            false
                        }
                        result.success(opened)
                    }

                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun initTts() {
        if (tts != null) return
        tts = TextToSpeech(this, this)
    }

    override fun onInit(status: Int) {
        if (status == TextToSpeech.SUCCESS) {
            tts?.language = Locale.US
            tts?.setSpeechRate(1.05f)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                tts?.setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build()
                )
            }
            tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {}
                override fun onDone(utteranceId: String?) {
                    finishUtteranceFocus(utteranceId)
                }
                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) {
                    finishUtteranceFocus(utteranceId)
                }
                override fun onError(utteranceId: String?, errorCode: Int) {
                    finishUtteranceFocus(utteranceId)
                }
                override fun onStop(utteranceId: String?, interrupted: Boolean) {
                    finishUtteranceFocus(utteranceId)
                }
            })
            ttsReady = true
            val queued = synchronized(pendingSpeech) {
                val copy = pendingSpeech.toList()
                pendingSpeech.clear()
                copy
            }
            queued.forEachIndexed { idx, (txt, flush, rate) ->
                speakText(txt, if (idx == 0) flush else false, rate)
            }
        }
    }

    private fun speakText(text: String, flush: Boolean, rate: Float) {
        if (!ttsReady) {
            synchronized(pendingSpeech) {
                if (flush) pendingSpeech.clear()
                pendingSpeech.add(Triple(text, flush, rate))
            }
            return
        }
        val utteranceId = UUID.randomUUID().toString()
        val droppedCount = synchronized(focusLock) {
            val dropped = if (flush) {
                val n = inFlightUtterances.size
                inFlightUtterances.clear()
                n
            } else {
                0
            }
            inFlightUtterances.add(utteranceId)
            dropped
        }
        repeat(droppedCount) { releaseDuckingFocus() }
        acquireDuckingFocus()
        tts?.setSpeechRate(rate.coerceIn(0.6f, 1.6f))
        val queueMode = if (flush) TextToSpeech.QUEUE_FLUSH else TextToSpeech.QUEUE_ADD
        tts?.speak(text, queueMode, null, utteranceId)
    }

    private fun finishUtteranceFocus(utteranceId: String?) {
        if (utteranceId == null) return
        val removed = synchronized(focusLock) { inFlightUtterances.remove(utteranceId) }
        if (removed) {
            releaseDuckingFocus()
        }
    }

    private fun acquireDuckingFocus() {
        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        synchronized(focusLock) {
            focusRefCount++
            if (focusRefCount == 1) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val req = sharedFocusRequest ?: AudioFocusRequest.Builder(
                        AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK
                    )
                        .setAudioAttributes(
                            AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                                .build()
                        )
                        .build()
                        .also { sharedFocusRequest = it }
                    am.requestAudioFocus(req)
                } else {
                    @Suppress("DEPRECATION")
                    am.requestAudioFocus(
                        null,
                        AudioManager.STREAM_NOTIFICATION,
                        AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK
                    )
                }
            }
            mainHandler.removeCallbacks(focusSafetyTimeout)
            mainHandler.postDelayed(focusSafetyTimeout, 12_000L)
        }
    }

    private fun releaseDuckingFocus() {
        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        synchronized(focusLock) {
            if (focusRefCount <= 0) return
            focusRefCount--
            if (focusRefCount == 0) {
                mainHandler.removeCallbacks(focusSafetyTimeout)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    sharedFocusRequest?.let { am.abandonAudioFocusRequest(it) }
                } else {
                    @Suppress("DEPRECATION")
                    am.abandonAudioFocus(null)
                }
            }
        }
    }

    private fun releaseAllAudioFocus() {
        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        synchronized(focusLock) {
            focusRefCount = 0
            inFlightUtterances.clear()
            mainHandler.removeCallbacks(focusSafetyTimeout)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                sharedFocusRequest?.let { am.abandonAudioFocusRequest(it) }
            } else {
                @Suppress("DEPRECATION")
                am.abandonAudioFocus(null)
            }
        }
    }

    private fun playBeepAndBuzz() {
        try {
            if (toneGenerator == null) {
                toneGenerator = try {
                    ToneGenerator(AudioManager.STREAM_NOTIFICATION, 75)
                } catch (_: RuntimeException) {
                    ToneGenerator(AudioManager.STREAM_MUSIC, 75)
                }
            }
            acquireDuckingFocus()
            toneGenerator?.startTone(ToneGenerator.TONE_PROP_BEEP, 110)
            mainHandler.postDelayed({ releaseDuckingFocus() }, 220L)
        } catch (_: Exception) {
            releaseDuckingFocus()
        }

        try {
            val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
            if (vibrator != null && vibrator.hasVibrator()) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrator.vibrate(VibrationEffect.createOneShot(55, VibrationEffect.DEFAULT_AMPLITUDE))
                } else {
                    @Suppress("DEPRECATION")
                    vibrator.vibrate(55)
                }
            }
        } catch (_: Exception) {}
    }

    private fun ensureNotificationChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        val ongoing = NotificationChannel(
            CHANNEL_ONGOING_ID,
            "Active Workout Timer",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "Live countdown while a WOD or rest timer is running"
            setSound(null, null)
            enableVibration(false)
        }
        val alerts = NotificationChannel(
            CHANNEL_ALERT_ID,
            "Timer Alerts",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Alerts when a rest interval or WOD finishes"
        }
        nm.createNotificationChannel(ongoing)
        nm.createNotificationChannel(alerts)
    }

    private fun launchAppPendingIntent(): PendingIntent {
        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getActivity(this, 0, intent, flags)
    }

    private fun canPostNotifications(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
    }

    private fun showOngoingNotification(
        title: String,
        body: String,
        remainingSec: Int,
        isRunning: Boolean
    ) {
        if (!canPostNotifications()) return
        val intent = Intent(this, TimerForegroundService::class.java).apply {
            action = TimerForegroundService.ACTION_START_OR_UPDATE
            putExtra(TimerForegroundService.EXTRA_TITLE, title)
            putExtra(TimerForegroundService.EXTRA_BODY, body)
            putExtra(TimerForegroundService.EXTRA_REMAINING_SEC, remainingSec)
            putExtra(TimerForegroundService.EXTRA_IS_RUNNING, isRunning)
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
        } catch (_: Exception) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(this, CHANNEL_ONGOING_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
            builder
                .setContentTitle(title)
                .setContentText(body)
                .setSmallIcon(applicationInfo.icon)
                .setOngoing(isRunning)
                .setOnlyAlertOnce(true)
                .setContentIntent(launchAppPendingIntent())
            nm.notify(NOTIF_ONGOING_ID, builder.build())
        }
    }

    private fun stopTimerForegroundService() {
        val intent = Intent(this, TimerForegroundService::class.java).apply {
            action = TimerForegroundService.ACTION_STOP
        }
        try {
            startService(intent)
        } catch (_: Exception) {}
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        nm?.cancel(NOTIF_ONGOING_ID)
    }

    private fun showAlertNotification(title: String, body: String) {
        if (!canPostNotifications()) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ALERT_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        builder
            .setContentTitle(title)
            .setContentText(body)
            .setSmallIcon(applicationInfo.icon)
            .setAutoCancel(true)
            .setContentIntent(launchAppPendingIntent())
        nm.notify(NOTIF_ALERT_ID, builder.build())
    }

    private fun findChildDocument(treeUri: Uri, treeDocId: String, displayName: String): Uri? {
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, treeDocId)
        contentResolver.query(
            childrenUri,
            arrayOf(
                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                DocumentsContract.Document.COLUMN_DISPLAY_NAME
            ),
            null,
            null,
            null
        )?.use { cursor ->
            while (cursor.moveToNext()) {
                val docId = cursor.getString(0)
                val name = cursor.getString(1)
                if (name == displayName) {
                    return DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                }
            }
        }
        return null
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_POST_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingNotifPermResult?.success(granted)
            pendingNotifPermResult = null
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_PICK_BACKUP_FOLDER) {
            val callback = pendingPickResult
            pendingPickResult = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                callback?.success(null)
                return
            }
            val uri = data.data!!
            try {
                contentResolver.takePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                )
                val docId = DocumentsContract.getTreeDocumentId(uri)
                val label = docId.substringAfterLast(':').substringAfterLast('/').ifBlank { "Selected Folder" }
                callback?.success(mapOf("uri" to uri.toString(), "label" to label))
            } catch (e: Exception) {
                callback?.error("PERMISSION_FAILED", e.message, null)
            }
        }
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (volumeKeyCaptureEnabled && keyCode == KeyEvent.KEYCODE_VOLUME_DOWN && event?.repeatCount == 0) {
            gymHudChannel?.invokeMethod("onVolumeKey", "volume_down")
            return true
        }
        return super.onKeyDown(keyCode, event)
    }

    override fun onDestroy() {
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        volumeKeyCaptureEnabled = false
        try {
            unregisterReceiver(timerActionReceiver)
        } catch (_: IllegalArgumentException) {}
        audioChannel = null
        gymHudChannel = null
        homeWidgetChannel = null
        remindersChannel = null
        // Intentionally do NOT cancel NOTIF_ONGOING_ID here so TimerForegroundService
        // survives Activity destruction, rotation, and background eviction (#255).
        tts?.stop()
        tts?.shutdown()
        tts = null
        toneGenerator?.release()
        toneGenerator = null
        releaseAllAudioFocus()
        ioExecutor.shutdown()
        super.onDestroy()
    }
}
