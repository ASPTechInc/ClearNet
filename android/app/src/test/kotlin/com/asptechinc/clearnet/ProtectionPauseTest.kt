// SPDX-FileCopyrightText: 2026 ASPTechnologies Incorporation
// SPDX-License-Identifier: MIT

package com.asptechinc.clearnet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ProtectionPauseTest {
    private val now = 1_800_000_000_000L

    @Test
    fun pausedUntilTheEndTime() {
        val until = now + ProtectionPause.PAUSE_MS
        assertTrue(ProtectionPause.isPaused(until, now))
        assertTrue(ProtectionPause.isPaused(until, until - 1))
        assertFalse(ProtectionPause.isPaused(until, until))
        assertFalse(ProtectionPause.isPaused(0L, now))
    }

    @Test
    fun clockSetBackDoesNotStretchThePause() {
        val until = now + ProtectionPause.PAUSE_MS
        assertFalse(ProtectionPause.isPaused(until, now - 60_000))
    }

    @Test
    fun firstPauseIsAllowed() {
        assertTrue(ProtectionPause.canPause(0L, now))
        assertEquals(0L, ProtectionPause.nextAllowedAt(0L))
    }

    @Test
    fun nextPauseOnlyAfterThreeDays() {
        val last = now - ProtectionPause.COOLDOWN_MS + 1
        assertFalse(ProtectionPause.canPause(last, now))
        assertTrue(ProtectionPause.canPause(now - ProtectionPause.COOLDOWN_MS, now))
    }

    @Test
    fun lastPauseInTheFutureIsNotAllowed() {
        assertFalse(ProtectionPause.canPause(now + 60_000, now))
    }
}
