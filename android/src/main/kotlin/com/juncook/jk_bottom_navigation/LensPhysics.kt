package com.juncook.jk_bottom_navigation

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/** An axis-aligned rectangle. Plain Kotlin, so the formulas run in JVM unit tests. */
data class Box2(val left: Float, val top: Float, val width: Float, val height: Float) {
    val right: Float get() = left + width
    val bottom: Float get() = top + height
    val midX: Float get() = left + width / 2f
    val midY: Float get() = top + height / 2f
}

data class Point2(val x: Float, val y: Float)

/**
 * Pure formulas for the lens behaviour. Mirrors `LensPhysics.swift` on iOS: lengths are in dp
 * (= pt on iOS) unless a function says it takes any consistent unit.
 */
object LensPhysics {
    /** Movement (dp) that still counts as a tap. */
    const val TAP_SLOP = 8f

    /** Spring for the release / tap settle: high damping, so no toy-like bounce. */
    const val SETTLE_DAMPING = 0.86f
    const val SETTLE_RESPONSE = 0.26f

    /** Spring for the pill turning into glass under the finger. */
    const val LIFT_DAMPING = 0.9f
    const val LIFT_RESPONSE = 0.24f

    /** How long (ms) a lens sent to another tab by a tap stays glass before it lands as the pill. */
    const val TRAVEL_MS = 240L

    /** The lens eases to the first touch for this long (ms); after that it follows 1:1. */
    const val GLIDE_MS = 180L

    const val BAR_PRESS_SCALE = 1.04f

    /** Underdamped, so the bar overshoots a little on the way up and on the way back. */
    const val BAR_BOUNCE_RESPONSE = 0.27f
    const val BAR_BOUNCE_DAMPING = 0.55f

    /** Shortest time (ms) the bar stays swollen, so that even a very quick tap shows the bounce. */
    const val BAR_MIN_PRESS_MS = 120L

    // Geometry

    const val REST_EXTRA_WIDTH = 19f
    const val REST_INSET = 5f
    const val HELD_EXTRA_WIDTH = 32f
    const val HELD_EXTRA_HEIGHT = 8f

    /** Magnification of the bar's content inside the lens, around the lens centre. */
    const val CONTENT_MAGNIFICATION = 1.22f

    /** How far (in tabs) the lens may be pulled past the end tabs. */
    const val MAX_OVERSCROLL = 0.08f

    /** Space (dp) the view keeps around the bar for the held lens and the swell. */
    const val LIFT_HEADROOM = 10f
    const val SIDE_ROOM = 20f
    const val BOTTOM_ROOM = 12f

    /** Gap (dp) between the bar and the round action button. */
    const val ACTION_GAP = 13f

    /** Space (dp) at both ends of the bar, so the wide lens stays inside it. */
    const val BAR_END_PADDING = 14f

    // Refraction at the rim

    const val REFRACTION_SLOPE = 0.5f
    const val REFRACTION_MAX_SHIFT = 3.67f

    /** Width (dp) of the two ends of the lens where glyphs are pulled sideways and fringed. */
    const val END_BAND = 7.3f
    const val END_STRETCH = 2f

    /** At rest the accent colour stops this far short of the pill's sides. */
    const val REST_CONTENT_INSET = 6f

    /** Offset (dp) of the orange / cyan dispersion copies in the end band. */
    const val DISPERSION_OFFSET = 2.2f

    /** Stiffness of a unit-mass spring with the given SwiftUI-style response (seconds). */
    fun stiffness(response: Float): Float {
        val w = 2f * PI.toFloat() / response
        return w * w
    }

    private fun lerp(a: Float, b: Float, t: Float) = a + (b - a) * t

    /** Lens width in dp; [hold] goes from 0 (resting pill) to 1 (held glass). */
    fun lensWidth(tabWidth: Float, hold: Float): Float =
        tabWidth + lerp(REST_EXTRA_WIDTH, HELD_EXTRA_WIDTH, hold.coerceIn(0f, 1f))

    /** Lens height in dp. */
    fun lensHeight(barHeight: Float, hold: Float): Float =
        max(lerp(barHeight - REST_INSET * 2, barHeight + HELD_EXTRA_HEIGHT, hold.coerceIn(0f, 1f)), 0f)

    fun magnification(hold: Float): Float = lerp(1f, CONTENT_MAGNIFICATION, hold.coerceIn(0f, 1f))

    /** Centre x of tab [index]. Any unit. */
    fun center(index: Int, tabWidth: Float): Float = (index + 0.5f) * tabWidth

    /** Limits the lens centre to the tabs, with a short rubber band past both ends. Any unit. */
    fun clampLens(x: Float, tabWidth: Float, count: Int): Float {
        if (count <= 0) return 0f
        val lo = tabWidth / 2f
        val hi = tabWidth * count - tabWidth / 2f
        val limit = tabWidth * MAX_OVERSCROLL
        if (x < lo) return lo - min((lo - x) * 0.25f, limit)
        if (x > hi) return hi + min((x - hi) * 0.25f, limit)
        return x
    }

    /** Tab index under [x]. Any unit. */
    fun indexAt(x: Float, tabWidth: Float, count: Int): Int {
        if (count <= 0 || tabWidth <= 0f) return 0
        return floor(x / tabWidth).toInt().coerceIn(0, count - 1)
    }

    fun isTap(distance: Float): Boolean = distance < TAP_SLOP

    /** Whether moving the lens from [from] to [to] is a trip to another tab, which it makes as glass. */
    fun isTravel(from: Float, to: Float, tabWidth: Float): Boolean = abs(to - from) > tabWidth / 2f

    /** Scale of the bar (not the action button); [press] is the value of the bounce spring. */
    fun barScale(press: Float, reduceMotion: Boolean = false): Float =
        if (reduceMotion) 1f else 1f + (BAR_PRESS_SCALE - 1f) * press

    // Bent bar edge. All lengths below are in dp.

    /** How far outwards the lens samples at [depth] inside its rim. */
    fun refractionShift(depth: Float): Float = min(max(depth, 0f) * REFRACTION_SLOPE, REFRACTION_MAX_SHIFT)

    /** Signed distance from (x, y) to the capsule filling [rect] (wider than tall). Negative inside. */
    fun capsuleSdf(x: Float, y: Float, rect: Box2): Float {
        val r = rect.height / 2f
        val dx = abs(x - rect.midX) - (rect.width / 2f - r)
        val dy = abs(y - rect.midY)
        return hypot(max(dx, 0f), dy) - r
    }

    private class Ray(val x: Float, val y: Float, val nx: Float, val ny: Float)

    /**
     * Where the outline of [bar] appears when seen through the held [lens]: the points of the lens
     * whose refracted sample falls on the bar's edge. One polyline per continuous piece.
     */
    fun bentOutline(lens: Box2, bar: Box2, steps: Int = 40): List<List<Point2>> {
        val r = lens.height / 2f
        if (r <= 0f || lens.width < lens.height || bar.width <= 0f || bar.height <= 0f || steps <= 0) {
            return emptyList()
        }

        // Rays going out from the lens's spine, in order around its outline.
        val rays = ArrayList<Ray>(steps * 4 + 1)
        val left = lens.left + r
        val right = lens.right - r
        val pi = PI.toFloat()
        for (i in 0 until steps) rays.add(Ray(left + (right - left) * i / steps, lens.midY, 0f, -1f))
        for (i in 0 until steps) {
            val a = -pi / 2 + pi * i / steps
            rays.add(Ray(right, lens.midY, cos(a), sin(a)))
        }
        for (i in 0 until steps) rays.add(Ray(right - (right - left) * i / steps, lens.midY, 0f, 1f))
        for (i in 0..steps) {
            val a = pi / 2 + pi * i / steps
            rays.add(Ray(left, lens.midY, cos(a), sin(a)))
        }

        val pieces = ArrayList<List<Point2>>()
        var piece = ArrayList<Point2>()
        var startsOnEdge = false
        for ((i, ray) in rays.withIndex()) {
            // Distance to the bar's edge of what is seen at `depth` inside the rim along the ray.
            fun seen(depth: Float): Float {
                val rho = r - depth + refractionShift(depth)
                return capsuleSdf(ray.x + ray.nx * rho, ray.y + ray.ny * rho, bar)
            }
            if (!(seen(r) < 0f && seen(0f) > 0f)) {
                if (piece.size > 1) pieces.add(piece)
                piece = ArrayList()
                continue
            }
            var lo = 0f
            var hi = r
            repeat(14) {
                val mid = (lo + hi) / 2f
                if (seen(mid) > 0f) lo = mid else hi = mid
            }
            if (i == 0) startsOnEdge = true
            val rho = r - lo
            piece.add(Point2(ray.x + ray.nx * rho, ray.y + ray.ny * rho))
        }
        // The outline is a loop: a piece running over the starting ray is one, not two.
        if (startsOnEdge && piece.size > 1 && pieces.isNotEmpty()) {
            pieces[0] = piece.dropLast(1) + pieces[0]
        } else if (piece.size > 1) {
            pieces.add(piece)
        }
        return pieces
    }
}
