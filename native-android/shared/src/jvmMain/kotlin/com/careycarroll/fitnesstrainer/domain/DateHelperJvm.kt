package com.careycarroll.fitnesstrainer.domain

import java.time.LocalDate

actual fun todayIsoDate(): String = LocalDate.now().toString()
actual fun nowEpochMillis(): Long = System.currentTimeMillis()
