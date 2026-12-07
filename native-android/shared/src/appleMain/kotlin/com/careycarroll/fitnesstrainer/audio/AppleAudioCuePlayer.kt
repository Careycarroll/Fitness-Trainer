package com.careycarroll.fitnesstrainer.audio

import platform.AVFAudio.AVSpeechBoundary
import platform.AVFAudio.AVSpeechSynthesizer
import platform.AVFAudio.AVSpeechUtterance
import platform.AVFAudio.AVSpeechSynthesisVoice
import platform.AudioToolbox.AudioServicesPlaySystemSound

class AppleAudioCuePlayer : AudioCuePlayer {
    private val synthesizer = AVSpeechSynthesizer()

    override fun startRestTimer(seconds: Int, label: String) {
        AudioServicesPlaySystemSound(1103u)
    }

    override fun adjustRestTimer(deltaSec: Int) {}
    override fun toggleRestTimer() {}
    override fun skipRestTimer() {
        synthesizer.stopSpeakingAtBoundary(AVSpeechBoundary.AVSpeechBoundaryImmediate)
    }

    override fun speakCue(text: String, buzz: Boolean, flush: Boolean) {
        if (buzz) AudioServicesPlaySystemSound(1103u)
        if (text.isBlank()) return
        if (flush) synthesizer.stopSpeakingAtBoundary(AVSpeechBoundary.AVSpeechBoundaryImmediate)
        val utterance = AVSpeechUtterance.speechUtteranceWithString(text).apply {
            voice = AVSpeechSynthesisVoice.voiceWithLanguage("en-US")
            rate = 0.52f
        }
        synthesizer.speakUtterance(utterance)
    }
}
