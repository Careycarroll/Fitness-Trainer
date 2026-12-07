package com.careycarroll.fitnesstrainer.timer

import android.content.Context
import com.careycarroll.fitnesstrainer.audio.AudioCuePlayer

class AndroidAudioCuePlayer(private val context: Context) : AudioCuePlayer {
    override fun startRestTimer(seconds: Int, label: String) = RestTimerService.start(context, seconds, label)
    override fun adjustRestTimer(deltaSec: Int) = RestTimerService.adjust(context, deltaSec)
    override fun toggleRestTimer() = RestTimerService.toggle(context)
    override fun skipRestTimer() = RestTimerService.skip(context)
    override fun speakCue(text: String, buzz: Boolean, flush: Boolean) = RestTimerService.speakCue(context, text, buzz, flush)
}
