// SPDX-FileCopyrightText: 2026 ASPTechnologies Incorporation
// SPDX-License-Identifier: MIT

package com.asptechinc.clearnet

import android.content.Context

/**
 * Lets the user turn blocking off for a short time, at most once per
 * cooldown. Both lengths come from the Flutter side (Constants.dart) with
 * each pause and are kept within [MIN_PAUSE_MS]..[MAX_PAUSE_MS] and at least
 * [MIN_COOLDOWN_MS]. The VPN and the accessibility service check [isPaused]
 * as they run, so blocking comes back by itself when the time is up, even if
 * the application was closed in the meantime.
 *
 * The start, end and next allowed time of a pause are saved when it starts,
 * so a pause keeps its lengths even if an update changes them. Times are
 * wall-clock milliseconds, so the cooldown survives a restart. A clock set
 * back before the pause started ends the pause, so it cannot be stretched
 * out. Setting the clock forward to get a pause early leaves the next one
 * even further away once the clock is put back.
 */
object ProtectionPause {
    private const val PREFS = "clearnet_pause"
    private const val KEY_PAUSED_AT = "paused_at"
    private const val KEY_PAUSED_UNTIL = "paused_until"
    private const val KEY_NEXT_ALLOWED_AT = "next_allowed_at"

    const val MIN_PAUSE_MS = 60 * 1000L
    const val MAX_PAUSE_MS = 60 * 60 * 1000L
    const val MIN_COOLDOWN_MS = 24 * 60 * 60 * 1000L

    enum class Result { PAUSED, COOLDOWN, BLOCKING_OFF }

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    internal fun isPaused(pausedAt: Long, pausedUntil: Long, now: Long): Boolean =
        now in pausedAt until pausedUntil

    internal fun canPause(nextAllowedAt: Long, now: Long): Boolean = now >= nextAllowedAt

    internal fun clampPause(durationMs: Long) = durationMs.coerceIn(MIN_PAUSE_MS, MAX_PAUSE_MS)

    internal fun clampCooldown(cooldownMs: Long) = cooldownMs.coerceAtLeast(MIN_COOLDOWN_MS)

    fun isPaused(context: Context): Boolean {
        val prefs = prefs(context)
        return isPaused(
            prefs.getLong(KEY_PAUSED_AT, 0L),
            prefs.getLong(KEY_PAUSED_UNTIL, 0L),
            System.currentTimeMillis(),
        )
    }

    /**
     * Starts a pause of [durationMs] if blocking is on and the cooldown from
     * the last pause is over. The next pause may start [cooldownMs] after this one.
     */
    @Synchronized
    fun pause(context: Context, durationMs: Long, cooldownMs: Long): Result {
        if (!DataStoreReader.readData(context).isBlockingEnabled) return Result.BLOCKING_OFF
        val prefs = prefs(context)
        val now = System.currentTimeMillis()
        if (!canPause(prefs.getLong(KEY_NEXT_ALLOWED_AT, 0L), now)) return Result.COOLDOWN
        // commit, not apply: the pause must be saved before it is reported as started
        prefs.edit()
            .putLong(KEY_PAUSED_AT, now)
            .putLong(KEY_PAUSED_UNTIL, now + clampPause(durationMs))
            .putLong(KEY_NEXT_ALLOWED_AT, now + clampCooldown(cooldownMs))
            .commit()
        return Result.PAUSED
    }

    /** Ends a pause early. The cooldown still runs from when it started. */
    fun resume(context: Context) {
        prefs(context).edit().putLong(KEY_PAUSED_UNTIL, 0L).commit()
    }

    /** For the Flutter side: pausedUntil is 0 unless paused, nextAllowedAt is 0 if a pause may start now. */
    fun status(context: Context): Map<String, Long> {
        val prefs = prefs(context)
        val now = System.currentTimeMillis()
        val pausedUntil = prefs.getLong(KEY_PAUSED_UNTIL, 0L)
        val nextAllowed = prefs.getLong(KEY_NEXT_ALLOWED_AT, 0L)
        return mapOf(
            "pausedUntil" to
                if (isPaused(prefs.getLong(KEY_PAUSED_AT, 0L), pausedUntil, now)) pausedUntil else 0L,
            "nextAllowedAt" to if (canPause(nextAllowed, now)) 0L else nextAllowed,
        )
    }
}
