package com.careycarroll.fitnesstrainer.domain

import platform.Foundation.NSDate
import platform.Foundation.NSDateFormatter
import platform.Foundation.timeIntervalSince1970

actual fun todayIsoDate(): String {
    val fmt = NSDateFormatter().apply {
        dateFormat = "yyyy-MM-dd"
    }
    return fmt.stringFromDate(NSDate())
}

actual fun nowEpochMillis(): Long =
    (NSDate().timeIntervalSince1970 * 1000.0).toLong()
