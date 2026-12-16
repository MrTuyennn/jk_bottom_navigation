package com.juncook.jk_bottom_navigation

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Mirrors the Swift Testing suite in example/ios/RunnerTests. */
class LensPhysicsTest {
    private val eps = 1e-3f

    @Test
    fun lensSizes() {
        assertEquals(88.7f, LensPhysics.lensWidth(69.7f, 0f), eps)
        assertEquals(101.7f, LensPhysics.lensWidth(69.7f, 1f), eps)
        assertEquals(54f, LensPhysics.lensHeight(64f, 0f), eps)
        assertEquals(72f, LensPhysics.lensHeight(64f, 1f), eps)
        // A spring that overshoots doesn't make the lens overshoot.
        assertEquals(72f, LensPhysics.lensHeight(64f, 1.2f), eps)
    }

    @Test
    fun magnificationRunsFromOneToTheHeldValue() {
        assertEquals(1f, LensPhysics.magnification(0f), eps)
        assertEquals(1.11f, LensPhysics.magnification(0.5f), eps)
        assertEquals(1.22f, LensPhysics.magnification(1f), eps)
    }

    @Test
    fun geometry() {
        assertEquals(50f, LensPhysics.center(0, 100f), eps)
        assertEquals(250f, LensPhysics.center(2, 100f), eps)
        assertEquals(120f, LensPhysics.clampLens(120f, 100f, 4), eps)
        assertEquals(0, LensPhysics.indexAt(-5f, 100f, 4))
        assertEquals(1, LensPhysics.indexAt(150f, 100f, 4))
        assertEquals(3, LensPhysics.indexAt(400f, 100f, 4))
    }

    @Test
    fun pullingPastTheEndsIsSmallAndBounded() {
        assertEquals(45f, LensPhysics.clampLens(30f, 100f, 4), eps)
        assertEquals(42f, LensPhysics.clampLens(-999f, 100f, 4), eps)
        assertEquals(358f, LensPhysics.clampLens(999f, 100f, 4), eps)
    }

    @Test
    fun onlyATripToAnotherTabIsTravel() {
        assertFalse(LensPhysics.isTravel(50f, 50f, 100f))
        assertFalse(LensPhysics.isTravel(50f, 99f, 100f))
        assertTrue(LensPhysics.isTravel(50f, 150f, 100f))
        assertTrue(LensPhysics.isTravel(350f, 50f, 100f))
    }

    @Test
    fun barSwellsOnlyWhilePressedAndNeverWithReduceMotion() {
        assertEquals(1f, LensPhysics.barScale(0f), eps)
        assertEquals(1.04f, LensPhysics.barScale(1f), eps)
        assertEquals(1f, LensPhysics.barScale(1f, reduceMotion = true), eps)
    }

    @Test
    fun springStiffnessFromResponse() {
        assertEquals(584f, LensPhysics.stiffness(LensPhysics.SETTLE_RESPONSE), 1f)
        assertEquals(541.5f, LensPhysics.stiffness(LensPhysics.BAR_BOUNCE_RESPONSE), 1f)
    }

    @Test
    fun capsuleDistance() {
        val rect = Box2(0f, 0f, 200f, 60f)
        assertEquals(-30f, LensPhysics.capsuleSdf(100f, 30f, rect), eps)
        assertEquals(0f, LensPhysics.capsuleSdf(100f, 60f, rect), eps)
        assertEquals(0f, LensPhysics.capsuleSdf(200f, 30f, rect), eps)
        assertEquals(10f, LensPhysics.capsuleSdf(210f, 30f, rect), eps)
        assertTrue(LensPhysics.capsuleSdf(195f, 55f, rect) > 0f)
    }

    @Test
    fun refractionIsZeroAtTheRimAndCapped() {
        assertEquals(0f, LensPhysics.refractionShift(0f), eps)
        assertEquals(2f, LensPhysics.refractionShift(4f), eps)
        assertEquals(3.67f, LensPhysics.refractionShift(30f), eps)
    }

    @Test
    fun barEdgeBendsInwardsInsideTheLens() {
        val bar = Box2(0f, 0f, 370f, 64f)
        val lens = Box2(150f, -4f, 102f, 72f)
        val pieces = LensPhysics.bentOutline(lens, bar)
        assertEquals(2, pieces.size)
        val top = pieces.flatten().filter { kotlin.math.abs(it.x - lens.midX) < 2f && it.y < 32f }
        assertTrue(top.isNotEmpty())
        // The bar's top edge is at y = 0; seen through the lens it sits lower.
        assertTrue(top.all { it.y > 1f && it.y < 8f })
    }

    @Test
    fun noBentEdgeWhenTheLensIsInsideTheBar() {
        val bar = Box2(0f, 0f, 370f, 64f)
        assertTrue(LensPhysics.bentOutline(Box2(150f, 12f, 90f, 40f), bar).isEmpty())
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
