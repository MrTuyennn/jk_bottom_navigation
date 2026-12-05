package com.juncook.jk_bottom_navigation

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class LensPhysicsTest {
    private val eps = 1e-4f

    @Test
    fun stretchIsClampedAndSymmetric() {
        assertEquals(0f, LensPhysics.stretch(0f), eps)
        assertEquals(0.5f, LensPhysics.stretch(600f), eps)
        assertEquals(0.5f, LensPhysics.stretch(-600f), eps)
        assertEquals(1f, LensPhysics.stretch(5000f), eps)
        assertEquals(0f, LensPhysics.stretch(5000f, reduceMotion = true), eps)
    }

    @Test
    fun lensScaleFollowsFormula() {
        assertEquals(1f, LensPhysics.lensScaleX(0f, holding = false), eps)
        assertEquals(1.55f, LensPhysics.lensScaleX(1f, holding = false), eps)
        assertEquals(1.16f, LensPhysics.lensScaleX(0f, holding = true), eps)
        assertEquals(1.16f * 1.55f, LensPhysics.lensScaleX(1f, holding = true), eps)
        assertEquals(1f / 1.18f, LensPhysics.lensScaleY(1f, holding = false), eps)
        assertEquals(1.12f, LensPhysics.lensScaleY(0f, holding = true), eps)
        assertEquals(1f, LensPhysics.lensScaleX(1f, holding = true, reduceMotion = true), eps)
        assertEquals(1f, LensPhysics.lensScaleY(1f, holding = true, reduceMotion = true), eps)
    }

    @Test
    fun iconScaleFallsOffWithDistance() {
        assertEquals(1.32f, LensPhysics.iconScale(0f, 100f, holding = true), eps)
        assertEquals(1.08f, LensPhysics.iconScale(0f, 100f, holding = false), eps)
        assertEquals(1f + 0.32f * 0.5f, LensPhysics.iconScale(45f, 100f, holding = true), eps)
        assertEquals(1f, LensPhysics.iconScale(90f, 100f, holding = true), eps)
        assertEquals(1f, LensPhysics.iconScale(500f, 100f, holding = true), eps)
        assertEquals(1f, LensPhysics.iconScale(0f, 100f, holding = true, reduceMotion = true), eps)
    }

    @Test
    fun geometry() {
        assertEquals(50f, LensPhysics.center(0, 100f), eps)
        assertEquals(250f, LensPhysics.center(2, 100f), eps)
        assertEquals(50f, LensPhysics.clampLens(-20f, 100f, 4), eps)
        assertEquals(350f, LensPhysics.clampLens(999f, 100f, 4), eps)
        assertEquals(120f, LensPhysics.clampLens(120f, 100f, 4), eps)
        assertEquals(0, LensPhysics.indexAt(-5f, 100f, 4))
        assertEquals(1, LensPhysics.indexAt(150f, 100f, 4))
        assertEquals(3, LensPhysics.indexAt(400f, 100f, 4))
    }

    @Test
    fun glassFormulas() {
        assertEquals(0f, LensPhysics.lensLift(0f), eps)
        assertEquals(5f, LensPhysics.lensLift(1f), eps)
        assertEquals(0f, LensPhysics.lensLift(1f, reduceMotion = true), eps)
        assertEquals(0f, LensPhysics.refraction(0f, 1f), eps)
        assertEquals(10f, LensPhysics.refraction(1f, 0f), eps)
        assertEquals(16f, LensPhysics.refraction(1f, 1f), eps)
        assertEquals(0f, LensPhysics.refraction(1f, 1f, reduceMotion = true), eps)
        assertEquals(0.12f, LensPhysics.dispersion(1f), eps)
        assertEquals(0.3f, LensPhysics.rimStrength(0f), eps)
        assertEquals(1f, LensPhysics.rimStrength(1f), eps)
    }

    @Test
    fun capsuleSdfAndBend() {
        // Capsule 200 x 60: centre is 30 deep, rim is 0, outside is positive.
        assertEquals(-30f, LensPhysics.capsuleSdf(0f, 0f, 100f, 30f), eps)
        assertEquals(0f, LensPhysics.capsuleSdf(0f, 30f, 100f, 30f), eps)
        assertEquals(0f, LensPhysics.capsuleSdf(100f, 0f, 100f, 30f), eps)
        assertEquals(10f, LensPhysics.capsuleSdf(110f, 0f, 100f, 30f), eps)
        assertTrue(LensPhysics.capsuleSdf(95f, 25f, 100f, 30f) > 0f) // rounded corner is outside
        assertEquals(1f, LensPhysics.edgeBend(0f), eps)
        assertEquals(0.25f, LensPhysics.edgeBend(0.5f), eps)
        assertEquals(0f, LensPhysics.edgeBend(1f), eps)
    }

    @Test
    fun tapSlop() {
        assertTrue(LensPhysics.isTap(7.9f))
        assertFalse(LensPhysics.isTap(8f))
    }

    @Test
    fun argbParsingHandlesLong() {
        assertEquals(0xFF2196F3.toInt(), TabBarState.argb(0xFF2196F3L))
        assertEquals(0x802196F3.toInt(), TabBarState.argb(0x802196F3L))
        assertEquals(null, TabBarState.argb(null))
    }
}
