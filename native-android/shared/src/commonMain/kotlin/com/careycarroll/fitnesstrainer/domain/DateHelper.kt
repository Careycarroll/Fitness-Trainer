package com.careycarroll.fitnesstrainer.domain

expect fun todayIsoDate(): String
expect fun nowEpochMillis(): Long

/**
 * Pure-Kotlin ISO-8601 (`YYYY-MM-DD`) calendar math using Howard Hinnant's civil-from-days
 * algorithm so date scheduling works identically across Android, Web (Wasm/JS), iOS, and macOS.
 */
object DateHelper {
    private val weekdayNames = listOf("mon", "tue", "wed", "thu", "fri", "sat", "sun")

    fun daysFromCivil(year: Int, month: Int, day: Int): Long {
        val y = if (month <= 2) year - 1L else year.toLong()
        val era = (if (y >= 0) y else y - 399) / 400
        val yoe = y - era * 400
        val m = month.toLong()
        val doy = (153 * (m + (if (m > 2) -3 else 9)) + 2) / 5 + day - 1
        val doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146097 + doe - 719468
    }

    fun civilFromDays(zInput: Long): Triple<Int, Int, Int> {
        val z = zInput + 719468
        val era = (if (z >= 0) z else z - 146096) / 146097
        val doe = z - era * 146097
        val yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
        val y = yoe + era * 400
        val doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        val mp = (5 * doy + 2) / 153
        val d = doy - (153 * mp + 2) / 5 + 1
        val m = mp + (if (mp < 10) 3 else -9)
        val year = y + (if (m <= 2) 1 else 0)
        return Triple(year.toInt(), m.toInt(), d.toInt())
    }

    fun parseEpochDays(isoDate: String): Long {
        val parts = isoDate.split("-")
        require(parts.size == 3) { "Invalid ISO date: $isoDate" }
        return daysFromCivil(parts[0].toInt(), parts[1].toInt(), parts[2].toInt())
    }

    fun formatIsoDate(epochDays: Long): String {
        val (y, m, d) = civilFromDays(epochDays)
        return "${y.toString().padStart(4, '0')}-${m.toString().padStart(2, '0')}-${d.toString().padStart(2, '0')}"
    }

    fun addDays(isoDate: String, days: Int): String =
        formatIsoDate(parseEpochDays(isoDate) + days.toLong())

    /**
     * Returns `"mon"`, `"tue"`, `"wed"`, `"thu"`, `"fri"`, `"sat"`, or `"sun"`.
     * Unix epoch 1970-01-01 (epochDays = 0) was a Thursday (index 3 in Mon=0..Sun=6).
     */
    fun dayOfWeekShort(isoDate: String): String {
        val days = parseEpochDays(isoDate)
        val idx = (((days + 3) % 7 + 7) % 7).toInt()
        return weekdayNames[idx]
    }

    private val monthNames = listOf(
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    )

    fun yearMonthOf(isoDate: String): Pair<Int, Int> {
        val parts = isoDate.split("-")
        require(parts.size == 3) { "Invalid ISO date: $isoDate" }
        return parts[0].toInt() to parts[1].toInt()
    }

    fun addMonths(year: Int, month: Int, delta: Int): Pair<Int, Int> {
        val total = year * 12 + (month - 1) + delta
        val y = kotlin.math.floor(total / 12.0).toInt()
        val m = ((total % 12) + 12) % 12 + 1
        return y to m
    }

    fun daysInMonth(year: Int, month: Int): Int = when (month) {
        1, 3, 5, 7, 8, 10, 12 -> 31
        4, 6, 9, 11 -> 30
        2 -> if ((year % 4 == 0 && year % 100 != 0) || (year % 400 == 0)) 29 else 28
        else -> 30
    }

    /** Returns `0` for Sunday, `1` for Monday, ..., `6` for Saturday. */
    fun firstDayOffsetSundayZero(year: Int, month: Int): Int {
        val days = daysFromCivil(year, month, 1)
        // 1970-01-01 was Thursday (4 in Sun=0..Sat=6)
        return (((days + 4) % 7 + 7) % 7).toInt()
    }

    fun monthName(month: Int): String = monthNames.getOrElse(month - 1) { "" }

    fun formatDate(year: Int, month: Int, day: Int): String =
        "${year.toString().padStart(4, '0')}-${month.toString().padStart(2, '0')}-${day.toString().padStart(2, '0')}"
}
