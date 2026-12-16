package com.juncook.jk_bottom_navigation

import android.os.Build
import android.os.SystemClock
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.AnimationSpec
import androidx.compose.animation.core.VectorConverter
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Chat
import androidx.compose.material.icons.filled.AccountBalanceWallet
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material.icons.filled.Call
import androidx.compose.material.icons.filled.Circle
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.Badge
import androidx.compose.material3.BadgedBox
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.material3.dynamicLightColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.ClipOp
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.drawscope.ContentDrawScope
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedback
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.changedToUp
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChanged
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.launch
import kotlin.math.max

/** Label margin from each side of the tab cell; small so 5 tabs keep one font size. */
private val LabelInset = 2.dp

private val FringeOrange = Color(1.0f, 0.55f, 0.2f)
private val FringeCyan = Color(0.25f, 0.8f, 1.0f)

/**
 * Floating capsule tab bar with a draggable "lens", plus optional round search button.
 * Same behaviour and geometry as `LensTabBar.swift` on iOS.
 *
 * Everything here is drawn in the Android view. The page behind the bar is frosted and refracted
 * by Flutter underneath this view (see `lens_backdrop.dart`), which is told where the bar and the
 * lens are through [onFrame]: bar `l, t, w, h`, lens `l, t, w, h` in dp of this view, then hold.
 */
@Composable
fun LensTabBar(
    state: TabBarState,
    reduceMotion: Boolean,
    onTap: (Int) -> Unit,
    onPreview: (Int) -> Unit,
    onSearchTap: () -> Unit,
    onFrame: (DoubleArray) -> Unit,
) {
    MaterialTheme(colorScheme = lensColorScheme(state.dark ?: isSystemInDarkTheme())) {
        BoxWithConstraints(
            Modifier
                .fillMaxSize()
                // Room around the bar for the held lens and the swell.
                .padding(
                    start = LensPhysics.SIDE_ROOM.dp,
                    end = LensPhysics.SIDE_ROOM.dp,
                    top = LensPhysics.LIFT_HEADROOM.dp,
                    bottom = LensPhysics.BOTTOM_ROOM.dp,
                ),
        ) {
            val barHeight = maxHeight
            Row(
                modifier = Modifier.fillMaxSize(),
                horizontalArrangement = Arrangement.spacedBy(LensPhysics.ACTION_GAP.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                TabsCapsule(
                    state = state,
                    reduceMotion = reduceMotion,
                    onTap = onTap,
                    onPreview = onPreview,
                    onFrame = onFrame,
                    modifier = Modifier.weight(1f).fillMaxHeight(),
                )
                AnimatedVisibility(
                    visible = state.showSearch,
                    enter = fadeIn() + scaleIn(),
                    exit = fadeOut() + scaleOut(),
                ) {
                    SearchButton(size = barHeight.value, onClick = onSearchTap)
                }
            }
        }
    }
}

@Composable
private fun lensColorScheme(dark: Boolean): ColorScheme {
    val context = LocalContext.current
    return when {
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ->
            if (dark) dynamicDarkColorScheme(context) else dynamicLightColorScheme(context)
        dark -> darkColorScheme()
        else -> lightColorScheme()
    }
}

@Composable
private fun SearchButton(size: Float, onClick: () -> Unit) {
    val colors = MaterialTheme.colorScheme
    Box(
        modifier = Modifier
            .size(size.dp)
            .shadow(8.dp, CircleShape, clip = false)
            .background(colors.surfaceContainer.copy(alpha = 0.95f), CircleShape)
            .pointerInput(Unit) { detectTapGestures(onTap = { onClick() }) }
            .semantics {
                role = Role.Button
                contentDescription = "Search"
                onClick { onClick(); true }
            },
        contentAlignment = Alignment.Center,
    ) {
        Icon(Icons.Filled.Search, contentDescription = null, tint = colors.onSurface)
    }
}

/**
 * Touch handling and animation state of the lens. One touch is tap, hold and drag at once: the
 * lens reacts on touch-down, follows the finger, and the tab under it is chosen on release (or
 * while dragging, with `changePageWhileDragging`). x values are px in the tab row.
 */
private class LensController(
    private val scope: CoroutineScope,
    private val state: TabBarState,
    selectedX: Float,
) {
    val lensX = Animatable(selectedX, Float.VectorConverter)
    val hold = Animatable(0f, Float.VectorConverter)
    val press = Animatable(0f, Float.VectorConverter)

    var tabWidth = 0f
    var reduceMotion = false
    var haptic: HapticFeedback? = null
    var onTap: (Int) -> Unit = {}
    var onPreview: (Int) -> Unit = {}

    var touchActive = false
        private set
    private var targetX = selectedX
    private var preview: Int? = null
    private var sentDuringTouch: Int? = null
    private var glideUntil = 0L
    private var travelUntil = 0L
    private var pressedAt = 0L
    private var landing: Job? = null
    private var release: Job? = null

    private val count: Int get() = state.items.size.coerceAtLeast(1)

    private fun now() = SystemClock.uptimeMillis()

    private fun spring(damping: Float, response: Float): AnimationSpec<Float> =
        spring(dampingRatio = damping, stiffness = LensPhysics.stiffness(response), visibilityThreshold = 0.001f)

    private val settle: AnimationSpec<Float>
        get() = if (reduceMotion) tween(150) else spring(LensPhysics.SETTLE_DAMPING, LensPhysics.SETTLE_RESPONSE)
    private val bounce = spring(LensPhysics.BAR_BOUNCE_DAMPING, LensPhysics.BAR_BOUNCE_RESPONSE)

    private fun tick() {
        haptic?.performHapticFeedback(HapticFeedbackType.SegmentTick)
    }

    fun down(rawX: Float) {
        val x = LensPhysics.clampLens(rawX, tabWidth, count)
        touchActive = true
        landing?.cancel()
        release?.cancel()
        val t = now()
        travelUntil = if (!reduceMotion && LensPhysics.isTravel(lensX.value, x, tabWidth)) t + LensPhysics.TRAVEL_MS else 0L
        sentDuringTouch = null
        preview = null
        glideUntil = t + LensPhysics.GLIDE_MS
        pressedAt = t
        if (!reduceMotion) {
            scope.launch { press.animateTo(1f, bounce) }
            // Reduce Motion: the pill only moves; it never turns into the lens.
            scope.launch { hold.animateTo(1f, spring(LensPhysics.LIFT_DAMPING, LensPhysics.LIFT_RESPONSE)) }
        }
        follow(x)
    }

    fun move(rawX: Float) {
        if (touchActive) follow(LensPhysics.clampLens(rawX, tabWidth, count))
    }

    private fun follow(x: Float) {
        targetX = x
        val t = now()
        scope.launch {
            // The first touch eases the lens over to the finger; after that it follows 1:1.
            if (t < glideUntil) lensX.animateTo(x, if (t < travelUntil) settle else tween(140)) else lensX.snapTo(x)
        }
        val idx = LensPhysics.indexAt(x, tabWidth, count)
        if (idx != (preview ?: state.selected)) {
            tick()
            preview = idx
            onPreview(idx)
            if (state.changePageWhileDragging && idx != state.selected) {
                state.selected = idx
                sentDuringTouch = idx
                onTap(idx)
            }
        }
    }

    fun up() {
        if (!touchActive) return
        val idx = LensPhysics.indexAt(targetX, tabWidth, count)
        state.selected = idx
        finish(idx)
        if (sentDuringTouch != idx) onTap(idx)
        sentDuringTouch = null
    }

    /** The touch was taken away: the lens goes back to the selected tab. */
    fun cancel() {
        if (!touchActive) return
        travelUntil = 0L
        finish(state.selected)
        sentDuringTouch = null
    }

    private fun finish(index: Int) {
        touchActive = false
        preview = null
        targetX = LensPhysics.center(index, tabWidth)
        val t = now()
        val remaining = travelUntil - t
        val swell = max(max(remaining, pressedAt + LensPhysics.BAR_MIN_PRESS_MS - t), 20L)
        release = scope.launch {
            delay(swell)
            // Not a child of this job: a new touch cancels the wait, and then takes over the spring.
            scope.launch { press.animateTo(0f, bounce) }
        }
        scope.launch { lensX.animateTo(targetX, settle) }
        // Still on its way to the tapped tab: let it get there as glass, then land.
        landing = scope.launch {
            if (remaining > 0) delay(remaining)
            scope.launch { hold.animateTo(0f, settle) }
        }
    }

    /** Moves the resting pill to the selected tab (setIndex from Dart, layout change). */
    suspend fun rest(index: Int, animate: Boolean) {
        if (touchActive) return
        targetX = LensPhysics.center(index, tabWidth)
        if (animate) lensX.animateTo(targetX, settle) else lensX.snapTo(targetX)
    }

    /** Accessibility activation. */
    fun activate(index: Int) {
        if (index !in state.items.indices) return
        state.selected = index
        onTap(index)
    }
}

private fun capsule(rect: Rect): Path = Path().apply {
    addRoundRect(RoundRect(rect, CornerRadius(rect.height / 2f)))
}

@Composable
private fun TabsCapsule(
    state: TabBarState,
    reduceMotion: Boolean,
    onTap: (Int) -> Unit,
    onPreview: (Int) -> Unit,
    onFrame: (DoubleArray) -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = MaterialTheme.colorScheme
    val dark = state.dark ?: isSystemInDarkTheme()
    val density = LocalDensity.current.density
    val scope = rememberCoroutineScope()
    val currentOnFrame by rememberUpdatedState(onFrame)

    BoxWithConstraints(modifier) {
        val count = state.items.size.coerceAtLeast(1)
        val barWidth = constraints.maxWidth.toFloat()
        val barHeight = constraints.maxHeight.toFloat()
        val endPad = LensPhysics.BAR_END_PADDING * density
        val tabWidth = ((barWidth - endPad * 2) / count).coerceAtLeast(1f)

        val lens = remember { LensController(scope, state, LensPhysics.center(state.selected, tabWidth)) }
        lens.tabWidth = tabWidth
        lens.reduceMotion = reduceMotion
        lens.haptic = LocalHapticFeedback.current
        lens.onTap = onTap
        lens.onPreview = onPreview

        LaunchedEffect(state.selected) { lens.rest(state.selected, animate = true) }
        LaunchedEffect(tabWidth) { lens.rest(state.selected, animate = false) }

        fun holdValue() = lens.hold.value.coerceIn(0f, 1f)

        /** The lens in the bar's own coordinates (px). */
        fun lensRect(): Rect {
            val h = holdValue()
            val w = LensPhysics.lensWidth(tabWidth / density, h) * density
            val height = LensPhysics.lensHeight(barHeight / density, h) * density
            val cx = endPad + lens.lensX.value
            val cy = barHeight / 2f
            return Rect(cx - w / 2f, cy - height / 2f, cx + w / 2f, cy + height / 2f)
        }

        /** Where the lens recolours and magnifies, in the tab row's coordinates. */
        fun contentRect(): Rect {
            val r = lensRect().translate(-endPad, 0f)
            val inset = LensPhysics.REST_CONTENT_INSET * density * (1f - holdValue())
            return Rect(r.left + inset, r.top, r.right - inset, r.bottom)
        }

        // Next to the action button the bar swells away from it.
        val anchorX = if (state.showSearch) 0.9f else 0.5f
        var origin by remember { mutableStateOf(Offset.Zero) }

        LaunchedEffect(barWidth, barHeight, anchorX, tabWidth) {
            snapshotFlow {
                val scale = LensPhysics.barScale(lens.press.value, reduceMotion)
                val ax = barWidth * anchorX
                val ay = barHeight / 2f
                fun place(r: Rect): List<Double> = listOf(
                    ((origin.x + ax + (r.left - ax) * scale) / density).toDouble(),
                    ((origin.y + ay + (r.top - ay) * scale) / density).toDouble(),
                    (r.width * scale / density).toDouble(),
                    (r.height * scale / density).toDouble(),
                )
                place(Rect(0f, 0f, barWidth, barHeight)) + place(lensRect()) + holdValue().toDouble()
            }.distinctUntilChanged().collect { currentOnFrame(it.toDoubleArray()) }
        }

        val accent = state.accent?.let { Color(it) } ?: colors.primary
        val pillColor = state.lensColor?.let { Color(it) }
            ?: state.accent?.let { Color(it).copy(alpha = 0.22f) }
            ?: colors.secondaryContainer
        val backdrop = state.backdrop
        // Over the frosted page the bar is a tint; without it, it has to carry itself.
        val fillAlpha = if (!backdrop) 0.95f else if (dark) 0.58f else 0.62f
        val fill = colors.surfaceContainer.copy(alpha = fillAlpha)
        val edge = if (dark) Color.White.copy(alpha = 0.14f) else Color.White.copy(alpha = 0.7f)

        Box(
            Modifier
                .fillMaxSize()
                .onGloballyPositioned { origin = it.positionInRoot() }
                .graphicsLayer {
                    val scale = LensPhysics.barScale(lens.press.value, reduceMotion)
                    scaleX = scale
                    scaleY = scale
                    transformOrigin = TransformOrigin(anchorX, 0.5f)
                }
                // A shadow would show through the translucent fill.
                .then(if (backdrop) Modifier else Modifier.shadow(8.dp, CircleShape, clip = false))
                .pointerInput(tabWidth, count) {
                    awaitEachGesture {
                        val down = awaitFirstDown(requireUnconsumed = false)
                        down.consume()
                        lens.down(down.position.x - endPad)
                        try {
                            while (true) {
                                val event = awaitPointerEvent()
                                val change = event.changes.firstOrNull { it.id == down.id } ?: break
                                if (change.changedToUp()) {
                                    change.consume()
                                    lens.up()
                                    break
                                }
                                if (change.isConsumed || !change.pressed) break
                                if (change.positionChanged()) {
                                    lens.move(change.position.x - endPad)
                                    change.consume()
                                }
                            }
                        } finally {
                            // Does nothing after `up()`.
                            lens.cancel()
                        }
                    }
                }
                .drawBehind {
                    val h = holdValue()
                    val bar = Rect(Offset.Zero, size)
                    val barPath = capsule(bar)
                    val glass = lensRect()
                    val lensPath = capsule(glass)
                    // The bar's surface, with a hole where the lens is glass.
                    clipPath(lensPath, ClipOp.Difference) {
                        drawPath(barPath, fill)
                        drawPath(barPath, edge, style = Stroke(1.dp.toPx()))
                    }
                    if (h < 1f) {
                        clipPath(lensPath) { drawPath(barPath, fill, alpha = 1f - h) }
                        drawPath(lensPath, pillColor, alpha = 1f - h)
                    }
                    if (h > 0f) {
                        if (!backdrop) drawPath(lensPath, Color.White, alpha = 0.07f * h)
                        bentBarEdge(glass, bar, h)
                    }
                },
        ) {
            Box(Modifier.fillMaxSize().padding(horizontal = LensPhysics.BAR_END_PADDING.dp)) {
                // Exactly one copy of the tabs shows at any point: the plain row outside the lens,
                // the accent row magnified inside it, stretched further in the two end zones.
                TabsRow(
                    state.items,
                    colors.onSurface.copy(alpha = if (dark) 1f else 0.78f),
                    badges = false,
                    textStyle = state.textStyle,
                    modifier = Modifier.drawWithContent {
                        clipPath(capsule(contentRect()), ClipOp.Difference) { this@drawWithContent.drawContent() }
                    },
                ) { index ->
                    Modifier.clearAndSetSemantics {
                        role = Role.Tab
                        contentDescription = state.items[index].title
                        selected = index == state.selected
                        state.items[index].badge?.takeIf { it > 0 }?.let { stateDescription = "$it" }
                        onClick { lens.activate(index); true }
                    }
                }
                for ((color, direction) in listOf(FringeOrange to -1f, FringeCyan to 1f)) {
                    TabsRow(
                        state.items,
                        color,
                        badges = false,
                        textStyle = state.textStyle,
                        active = true,
                        modifier = Modifier
                            .graphicsLayer { alpha = holdValue() * 0.75f }
                            .drawWithContent {
                                if (holdValue() > 0.01f) {
                                    val shift = LensPhysics.DISPERSION_OFFSET * density * direction
                                    val r = contentRect()
                                    endZone(r, holdValue(), right = false, shift = shift)
                                    endZone(r, holdValue(), right = true, shift = shift)
                                }
                            },
                    )
                }
                TabsRow(
                    state.items,
                    accent,
                    badges = false,
                    textStyle = state.textStyle,
                    active = true,
                    modifier = Modifier.drawWithContent {
                        val h = holdValue()
                        val r = contentRect()
                        val g = LensPhysics.magnification(h)
                        val band = LensPhysics.END_BAND * density * h
                        val full = lensRect().translate(-endPad, 0f)
                        clipPath(capsule(r)) {
                            clipRect(left = full.left + band, top = -size.height, right = full.right - band, bottom = size.height * 2) {
                                withTransform({ scale(g, g, Offset(full.center.x, size.height / 2f)) }) {
                                    this@drawWithContent.drawContent()
                                }
                            }
                        }
                        if (h > 0f) {
                            endZone(r, h, right = false, shift = 0f)
                            endZone(r, h, right = true, shift = 0f)
                        }
                    },
                )
                TabsRow(state.items, Color.Transparent, badges = true, textStyle = state.textStyle)
            }

            Box(
                Modifier.fillMaxSize().drawBehind {
                    val h = holdValue()
                    if (h > 0f) lensRim(lensRect(), h)
                },
            )
        }
    }
}

/**
 * One end of the lens: the row stretched sideways, continuing the magnified middle without a jump.
 * [shift] moves the copy sideways (dispersion). [content] is the lens in row coordinates.
 */
private fun ContentDrawScope.endZone(content: Rect, hold: Float, right: Boolean, shift: Float) {
    val g = LensPhysics.magnification(hold)
    val x = content.center.x
    val inset = LensPhysics.REST_CONTENT_INSET * density * (1f - hold)
    val band = LensPhysics.END_BAND * density * hold
    val edge = if (right) content.right + inset - band else content.left - inset + band
    val anchor = x + (edge - x) / g
    val stretch = g * (1f + (LensPhysics.END_STRETCH - 1f) * hold)
    val far = size.width * 2
    clipPath(capsule(content)) {
        clipRect(
            left = if (right) edge else -far,
            top = -size.height,
            right = if (right) far else edge,
            bottom = size.height * 2,
        ) {
            withTransform({
                translate(left = edge - anchor + shift)
                scale(stretch, g, Offset(anchor, size.height / 2f))
            }) {
                this@endZone.drawContent()
            }
        }
    }
}

/** The bar's outline as the held lens shows it, bent inwards above and below. */
private fun DrawScope.bentBarEdge(lens: Rect, bar: Rect, hold: Float) {
    val d = density
    fun Rect.toDp() = Box2(left / d, top / d, width / d, height / d)
    val path = Path()
    for (piece in LensPhysics.bentOutline(lens.toDp(), bar.toDp())) {
        path.moveTo(piece[0].x * d, piece[0].y * d)
        for (i in 1 until piece.size) path.lineTo(piece[i].x * d, piece[i].y * d)
    }
    drawPath(
        path, Color.Black,
        alpha = 0.10f * hold,
        style = Stroke(width = 3.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round),
    )
    drawPath(
        path,
        Brush.verticalGradient(
            listOf(Color.White.copy(alpha = 0.42f), Color.White.copy(alpha = 0.2f), Color.White.copy(alpha = 0.34f)),
            startY = lens.top,
            endY = lens.bottom,
        ),
        alpha = hold,
        style = Stroke(width = 1.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round),
    )
}

/** Thin bright rim (top brighter) plus an orange / cyan prism glint on the sides. */
private fun DrawScope.lensRim(rect: Rect, strength: Float) {
    fun stroke(brush: Brush, width: Float) {
        val inset = width / 2f
        drawRoundRect(
            brush = brush,
            topLeft = Offset(rect.left + inset, rect.top + inset),
            size = Size(rect.width - width, rect.height - width),
            cornerRadius = CornerRadius((rect.height - width) / 2f),
            style = Stroke(width = width),
            alpha = strength,
        )
    }
    stroke(
        Brush.verticalGradient(
            listOf(Color.White.copy(alpha = 0.85f), Color.White.copy(alpha = 0.12f), Color.White.copy(alpha = 0.45f)),
            startY = rect.top,
            endY = rect.bottom,
        ),
        1.dp.toPx(),
    )
    val cyan = Color(0.35f, 0.85f, 1.0f, 0.9f)
    stroke(
        Brush.sweepGradient(
            0f to cyan,
            0.14f to Color.Transparent,
            0.36f to Color.Transparent,
            0.5f to Color(1.0f, 0.62f, 0.25f, 0.9f),
            0.64f to Color.Transparent,
            0.86f to Color.Transparent,
            1f to cyan,
            center = rect.center,
        ),
        1.5.dp.toPx(),
    )
}

/** One row of tab glyphs. [cellSemantics] is only given for the base row. */
@Composable
private fun TabsRow(
    items: List<TabItemData>,
    color: Color,
    badges: Boolean,
    textStyle: TabTextStyle,
    modifier: Modifier = Modifier,
    active: Boolean = false,
    cellSemantics: ((Int) -> Modifier)? = null,
) {
    Row(modifier.fillMaxSize().then(if (cellSemantics == null) Modifier.clearAndSetSemantics {} else Modifier)) {
        items.forEachIndexed { index, item ->
            TabGlyph(
                item = item,
                color = color,
                textStyle = textStyle,
                active = active,
                badge = if (badges) item.badge?.takeIf { it > 0 } else null,
                modifier = Modifier
                    .weight(1f)
                    .fillMaxHeight()
                    .then(cellSemantics?.invoke(index) ?: Modifier),
            )
        }
    }
}

/** Icon + label of one tab. */
@Composable
private fun TabGlyph(
    item: TabItemData,
    color: Color,
    textStyle: TabTextStyle,
    active: Boolean,
    badge: Int?,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier,
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        BadgedBox(
            badge = {
                if (badge != null) {
                    Badge(modifier = Modifier.offset(x = 2.dp)) {
                        Text(if (badge > 99) "99+" else "$badge")
                    }
                }
            },
        ) {
            // Active (inside the lens) icon if given, else the single icon.
            val image = (if (active) item.selectedIconImage else null) ?: item.iconImage
            if (image != null) {
                // The PNG is `24 dp × density` px, so it maps 1:1 onto a 24 dp box.
                Icon(image, contentDescription = null, modifier = Modifier.size(24.dp), tint = color)
            } else {
                Icon(iconFor(item.icon), contentDescription = null, tint = color)
            }
        }
        Text(
            text = item.title,
            color = color,
            fontSize = textStyle.size,
            fontWeight = textStyle.weight,
            fontStyle = textStyle.style,
            letterSpacing = textStyle.spacing,
            fontFamily = textStyle.family,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            // Keep the label inside the resting lens: long titles shrink, then ellipsize.
            autoSize = TextAutoSize.StepBased(
                minFontSize = textStyle.size * 0.8f,
                maxFontSize = textStyle.size,
                stepSize = 0.25.sp,
            ),
            modifier = Modifier.padding(horizontal = LabelInset),
        )
    }
}

internal fun iconFor(key: String): ImageVector = when (key) {
    "chat" -> Icons.AutoMirrored.Filled.Chat
    "call" -> Icons.Filled.Call
    "person" -> Icons.Filled.Person
    "settings" -> Icons.Filled.Settings
    "home" -> Icons.Filled.Home
    "chart" -> Icons.Filled.BarChart
    "search" -> Icons.Filled.Search
    "notifications" -> Icons.Filled.Notifications
    "wallet" -> Icons.Filled.AccountBalanceWallet
    "star" -> Icons.Filled.Star
    else -> Icons.Filled.Circle
}
