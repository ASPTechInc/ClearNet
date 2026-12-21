// SPDX-FileCopyrightText: 2026 ASPTechnologies Incorporation
// SPDX-License-Identifier: MIT

package com.asptechinc.clearnet

import android.content.Context

/**
 * Lets the user turn blocking off for five minutes, at most once every three
 * days. The VPN and the accessibility service check [isPaused] as they run,
 * so blocking comes back by itself when the time is up, even if the app was
 * closed in the meantime.
 *
 * Times are wall-clock milliseconds, so the three days survive a restart.
 * A pause that ends more than five minutes from now is ignored, so setting
 * the clock back cannot stretch it out. Setting the clock forward to get a
 * pause early leaves the next one even further away once the clock is put back.
 */
object ProtectionPause {
    private const val PREFS = "clearnet_pause"
    private const val KEY_PAUSED_UNTIL = "paused_until"
    private const val KEY_LAST_PAUSE = "last_pause_at"

    const val PAUSE_MS = 5 * 60 * 1000L
    const val COOLDOWN_MS = 3 * 24 * 60 * 60 * 1000L

    enum class Result { PAUSED, COOLDOWN, BLOCKING_OFF }

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    internal fun isPaused(pausedUntil: Long, now: Long): Boolean =
        now < pausedUntil && pausedUntil - now <= PAUSE_MS

    /** When the next pause may start, or 0 if one may start now. */
    internal fun nextAllowedAt(lastPauseAt: Long): Long =
        if (lastPauseAt == 0L) 0L else lastPauseAt + COOLDOWN_MS

    internal fun canPause(lastPauseAt: Long, now: Long): Boolean =
        now >= nextAllowedAt(lastPauseAt)

    fun isPaused(context: Context): Boolean =
        isPaused(prefs(context).getLong(KEY_PAUSED_UNTIL, 0L), System.currentTimeMillis())

    /** Starts a five-minute pause if blocking is on and the last one was three or more days ago. */
    @Synchronized
    fun pause(context: Context): Result {
        if (!DataStoreReader.readData(context).isBlockingEnabled) return Result.BLOCKING_OFF
        val prefs = prefs(context)
        val now = System.currentTimeMillis()
        if (!canPause(prefs.getLong(KEY_LAST_PAUSE, 0L), now)) return Result.COOLDOWN
        // commit, not apply: the pause must be saved before it is reported as started
        prefs.edit()
            .putLong(KEY_LAST_PAUSE, now)
            .putLong(KEY_PAUSED_UNTIL, now + PAUSE_MS)
            .commit()
        return Result.PAUSED
    }

    /** Ends a pause early. It still counts towards the three days. */
    fun resume(context: Context) {
        prefs(context).edit().putLong(KEY_PAUSED_UNTIL, 0L).commit()
    }

    /** For the Flutter side: pausedUntil is 0 unless paused, nextAllowedAt is 0 if a pause may start now. */
    fun status(context: Context): Map<String, Long> {
        val prefs = prefs(context)
        val now = System.currentTimeMillis()
        val pausedUntil = prefs.getLong(KEY_PAUSED_UNTIL, 0L)
        val nextAllowed = nextAllowedAt(prefs.getLong(KEY_LAST_PAUSE, 0L))
        return mapOf(
            "pausedUntil" to if (isPaused(pausedUntil, now)) pausedUntil else 0L,
            "nextAllowedAt" to if (now >= nextAllowed) 0L else nextAllowed,
        )
    }
}
