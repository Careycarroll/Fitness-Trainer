package com.careycarroll.fitnesstrainer.audio

import java.awt.Toolkit

class JvmAudioCuePlayer : AudioCuePlayer {
    @Volatile
    private var activeSpeechProcess: Process? = null

    private val isMacOs: Boolean =
        System.getProperty("os.name").orEmpty().lowercase().contains("mac")

    override fun startRestTimer(seconds: Int, label: String) {
        runCatching { Toolkit.getDefaultToolkit().beep() }
    }

    override fun adjustRestTimer(deltaSec: Int) {}

    override fun toggleRestTimer() {}

    override fun skipRestTimer() {
        activeSpeechProcess?.destroy()
        activeSpeechProcess = null
    }

    override fun speakCue(text: String, buzz: Boolean, flush: Boolean) {
        if (buzz) runCatching { Toolkit.getDefaultToolkit().beep() }
        if (text.isBlank() || !isMacOs) return
        if (flush) {
            activeSpeechProcess?.destroy()
            activeSpeechProcess = null
        }
        runCatching {
            activeSpeechProcess = ProcessBuilder("/usr/bin/say", text).start()
        }
    }
}
