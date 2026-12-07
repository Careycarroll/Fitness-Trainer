package com.careycarroll.fitnesstrainer.audio

@JsFun("""(text, flush) => {
    try {
        if (!('speechSynthesis' in window) || !text) return;
        if (flush) window.speechSynthesis.cancel();
        const u = new SpeechSynthesisUtterance(text);
        u.rate = 1.05;
        window.speechSynthesis.speak(u);
    } catch (e) {}
}""")
private external fun jsSpeak(text: String, flush: Boolean)

@JsFun("""(freq, durationMs) => {
    try {
        const Ctx = window.AudioContext || window.webkitAudioContext;
        if (!Ctx) return;
        window.__ftAudioCtx = window.__ftAudioCtx || new Ctx();
        const ctx = window.__ftAudioCtx;
        const osc = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.frequency.value = freq;
        gain.gain.value = 0.08;
        osc.connect(gain);
        gain.connect(ctx.destination);
        osc.start();
        osc.stop(ctx.currentTime + durationMs / 1000);
    } catch (e) {}
}""")
private external fun jsBeep(freq: Int, durationMs: Int)

class WebAudioCuePlayer : AudioCuePlayer {
    override fun startRestTimer(seconds: Int, label: String) {
        jsBeep(880, 140)
    }

    override fun adjustRestTimer(deltaSec: Int) {}
    override fun toggleRestTimer() {}
    override fun skipRestTimer() {}

    override fun speakCue(text: String, buzz: Boolean, flush: Boolean) {
        if (buzz) jsBeep(if (text.isNotBlank()) 880 else 660, if (text.isNotBlank()) 160 else 90)
        if (text.isNotBlank()) jsSpeak(text, flush)
    }
}
