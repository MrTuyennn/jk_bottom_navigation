package com.juncook.jk_bottom_navigation

import android.graphics.RenderEffect
import android.graphics.RuntimeShader
import androidx.annotation.RequiresApi
import androidx.compose.ui.graphics.asComposeRenderEffect

/**
 * Lens refraction + chromatic dispersion (Android 13+). Mirrors `LensShaders.metal` on iOS and
 * [LensPhysics.capsuleSdf] / [LensPhysics.edgeBend].
 */
private const val LENS_AGSL = """
uniform shader content;
uniform float2 center;
uniform float2 halfSize;
uniform float refraction;
uniform float dispersion;

half4 main(float2 p) {
    float radius = halfSize.y;
    float2 q = p - center;
    float2 d = abs(q) - (halfSize - float2(radius, radius));
    float sdf = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - radius;
    if (sdf >= 0.0) {
        return content.eval(p);
    }
    float depth = clamp(-sdf / radius, 0.0, 1.0);
    float bend = (1.0 - depth) * (1.0 - depth);
    float2 n = normalize(q / max(halfSize, float2(1.0, 1.0)) + float2(0.0001, 0.0001));
    // Sample further out near the rim: content just outside the lens is squeezed in and bent.
    float2 off = n * refraction * bend;
    half4 g = content.eval(p + off);
    half4 r = content.eval(p + off * (1.0 + dispersion));
    half4 b = content.eval(p + off * (1.0 - dispersion));
    return half4(r.r, g.g, b.b, max(max(r.a, g.a), b.a));
}
"""

@RequiresApi(33)
internal class LensShader {
    private val shader = RuntimeShader(LENS_AGSL)

    fun effect(
        centerX: Float,
        centerY: Float,
        halfWidth: Float,
        halfHeight: Float,
        refractionPx: Float,
        dispersion: Float,
    ): androidx.compose.ui.graphics.RenderEffect {
        shader.setFloatUniform("center", centerX, centerY)
        shader.setFloatUniform("halfSize", halfWidth, halfHeight)
        shader.setFloatUniform("refraction", refractionPx)
        shader.setFloatUniform("dispersion", dispersion)
        return RenderEffect.createRuntimeShaderEffect(shader, "content").asComposeRenderEffect()
    }
}
