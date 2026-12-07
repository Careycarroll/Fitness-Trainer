package com.careycarroll.fitnesstrainer.audio

/**
 * Multiplatform workout audio & rest timer interface.
 * Android implements this via `RestTimerService`; Web/iOS/macOS provide their own implementations.
 */
interface AudioCuePlayer {
    fun startRestTimer(seconds: Int, label: String)
    fun adjustRestTimer(deltaSec: Int)
    fun toggleRestTimer()
    fun skipRestTimer()
    fun speakCue(text: String, buzz: Boolean = false, flush: Boolean = true)
}
