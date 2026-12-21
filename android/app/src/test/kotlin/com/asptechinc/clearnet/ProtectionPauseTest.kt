// SPDX-FileCopyrightText: 2026 ASPTechnologies Incorporation
// SPDX-License-Identifier: MIT

package com.asptechinc.clearnet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ProtectionPauseTest {
    private val now = 1_800_000_000_000L
    private val fiveMinutes = 5 * 60 * 1000L

    @Test
    fun pausedFromTheStartUntilTheEnd() {
        val until = now + fiveMinutes
        assertTrue(ProtectionPause.isPaused(now, until, now))
        assertTrue(ProtectionPause.isPaused(now, until, until - 1))
        assertFalse(ProtectionPause.isPaused(now, until, until))
        assertFalse(ProtectionPause.isPaused(0L, 0L, now))
    }

    @Test
    fun clockSetBackEndsThePause() {
        assertFalse(ProtectionPause.isPaused(now, now + fiveMinutes, now - 1))
    }

    @Test
    fun firstPauseIsAllowed() {
        assertTrue(ProtectionPause.canPause(0L, now))
    }

    @Test
    fun nextPauseOnlyFromTheSavedTime() {
        assertFalse(ProtectionPause.canPause(now + 1, now))
        assertTrue(ProtectionPause.canPause(now, now))
    }

    @Test
    fun pauseLengthIsKeptWithinLimits() {
        assertEquals(fiveMinutes, ProtectionPause.clampPause(fiveMinutes))
        assertEquals(ProtectionPause.MIN_PAUSE_MS, ProtectionPause.clampPause(0L))
        assertEquals(ProtectionPause.MAX_PAUSE_MS, ProtectionPause.clampPause(Long.MAX_VALUE))
    }

    @Test
    fun cooldownIsAtLeastADay() {
        val threeDays = 3 * 24 * 60 * 60 * 1000L
        assertEquals(threeDays, ProtectionPause.clampCooldown(threeDays))
        assertEquals(ProtectionPause.MIN_COOLDOWN_MS, ProtectionPause.clampCooldown(0L))
    }
}
