package com.juncook.jk_bottom_navigation

import kotlin.math.abs
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min

/**
 * Pure formulas for the lens behaviour. Mirrors `LensPhysics.swift` on iOS.
 * Distances are in any consistent unit (px in the UI); velocities are in dp/s.
 */
object LensPhysics {
    /** Long-press duration (ms) before the lens is "held". */
    const val LONG_PRESS_MS = 250L

    /** Movement (dp) before the long press that still counts as a tap. */
    const val TAP_SLOP_DP = 8f

    /** Spring damping ratio for tap / release (bouncy). */
    const val SPRING_DAMPING = 0.58f

    /** Spring stiffness for tap / release. */
    const val SPRING_STIFFNESS = 380f

    const val HOLD_SCALE_X = 1.16f
    const val HOLD_SCALE_Y = 1.12f

    /** Velocity (dp/s) giving full stretch. */
    const val MAX_STRETCH_VELOCITY = 1200f

    /** stretch = clamp(|vx| / 1200, 0, 1). Always 0 when [reduceMotion]. */
    fun stretch(velocityX: Float, reduceMotion: Boolean = false): Float =
        if (reduceMotion) 0f else (abs(velocityX) / MAX_STRETCH_VELOCITY).coerceIn(0f, 1f)

    /** Horizontal lens scale: hold scale × (1 + stretch·0.55). */
    fun lensScaleX(stretch: Float, holding: Boolean, reduceMotion: Boolean = false): Float {
        if (reduceMotion) return 1f
        val base = if (holding) HOLD_SCALE_X else 1f
        return base * (1f + stretch * 0.55f)
    }

    /** Vertical lens scale: hold scale / (1 + stretch·0.18). */
    fun lensScaleY(stretch: Float, holding: Boolean, reduceMotion: Boolean = false): Float {
        if (reduceMotion) return 1f
        val base = if (holding) HOLD_SCALE_Y else 1f
        return base / (1f + stretch * 0.18f)
    }

    /** iconScale = 1 + k·max(0, 1 − dist/(tabWidth·0.9)); k = 0.32 held, 0.08 otherwise. */
    fun iconScale(distance: Float, tabWidth: Float, holding: Boolean, reduceMotion: Boolean = false): Float {
        if (reduceMotion || tabWidth <= 0f) return 1f
        val k = if (holding) 0.32f else 0.08f
        return 1f + k * max(0f, 1f - abs(distance) / (tabWidth * 0.9f))
    }

    /** Centre x of tab [index]. */
    fun center(index: Int, tabWidth: Float): Float = (index + 0.5f) * tabWidth

    /** Clamps the lens centre so the lens stays inside the bar. */
    fun clampLens(x: Float, tabWidth: Float, count: Int): Float {
        if (count <= 0) return 0f
        val lo = tabWidth / 2f
        val hi = tabWidth * count - tabWidth / 2f
        return min(max(x, lo), hi)
    }

    /** Tab index under [x]. */
    fun indexAt(x: Float, tabWidth: Float, count: Int): Int {
        if (count <= 0 || tabWidth <= 0f) return 0
        return floor(x / tabWidth).toInt().coerceIn(0, count - 1)
    }

    // Glass

    /** Empty space (dp) above the bar so the lifted lens can rise over its top edge. */
    const val LIFT_HEADROOM_DP = 10f

    /** How far (dp) the held lens rises. */
    const val MAX_LIFT_DP = 5f

    /** Lens lift: 5dp × hold progress (0 with reduce motion). */
    fun lensLift(holdProgress: Float, reduceMotion: Boolean = false): Float =
        if (reduceMotion) 0f else MAX_LIFT_DP * holdProgress.coerceIn(0f, 1f)

    /** Max refraction displacement (dp) at the rim: hold · (10 + 6·stretch). 0 with reduce motion. */
    fun refraction(holdProgress: Float, stretch: Float, reduceMotion: Boolean = false): Float =
        if (reduceMotion) 0f else holdProgress.coerceIn(0f, 1f) * (10f + 6f * stretch.coerceIn(0f, 1f))

    /** Relative red/blue split of the refraction (chromatic dispersion): 0.12 · hold. */
    fun dispersion(holdProgress: Float): Float = 0.12f * holdProgress.coerceIn(0f, 1f)

    /** Rim highlight opacity: 0.3 at rest → 1 while held. */
    fun rimStrength(holdProgress: Float): Float = 0.3f + 0.7f * holdProgress.coerceIn(0f, 1f)

    /**
     * Signed distance from (qx, qy) — relative to the lens centre — to a horizontal capsule with
     * the given half size. Negative inside. Same formula as the AGSL / Metal shaders.
     */
    fun capsuleSdf(qx: Float, qy: Float, halfWidth: Float, halfHeight: Float): Float {
        val r = halfHeight
        val dx = abs(qx) - (halfWidth - r)
        val dy = abs(qy) - (halfHeight - r)
        val outside = kotlin.math.hypot(max(dx, 0f), max(dy, 0f))
        return outside + min(max(dx, dy), 0f) - r
    }

    /** Refraction profile used by the shaders: (1 − depth)², depth = 0 at the rim, 1 at the core. */
    fun edgeBend(depth: Float): Float {
        val d = depth.coerceIn(0f, 1f)
        return (1f - d) * (1f - d)
    }

    /** Whether a gesture that moved [distanceDp] before the long press is a tap. */
    fun isTap(distanceDp: Float): Boolean = distanceDp < TAP_SLOP_DP
}
