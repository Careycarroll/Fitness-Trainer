package com.careycarroll.fitnesstrainer.domain

import kotlin.js.JsNumber

@JsFun("() => new Date().toISOString().slice(0, 10)")
private external fun jsTodayIsoDate(): String

@JsFun("() => Date.now()")
private external fun jsNowMillis(): JsNumber

actual fun todayIsoDate(): String = jsTodayIsoDate()
actual fun nowEpochMillis(): Long = jsNowMillis().toDouble().toLong()
