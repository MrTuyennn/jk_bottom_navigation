package com.juncook.jk_bottom_navigation

import android.os.Build
import android.os.SystemClock
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.AnimationSpec
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectDragGesturesAfterLongPress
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
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.ClipOp
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.util.VelocityTracker
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalViewConfiguration
import androidx.compose.ui.platform.ViewConfiguration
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
import androidx.compose.ui.util.lerp
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private val LensInset = 4.dp
private val LensSideInset = (-8).dp

/** Space at both ends of the bar, so the wide lens stays inside it. */
private val BarEndPadding = 12.dp

/** Label margin from each side of the tab cell; small so 5 tabs keep one font size. */
private val LabelInset = 2.dp

/** Floating capsule tab bar with a draggable lens, plus optional round search button. */
@Composable
fun LensTabBar(
    state: TabBarState,
    reduceMotion: Boolean,
    onTap: (Int) -> Unit,
    onPreview: (Int) -> Unit,
    onSearchTap: () -> Unit,
) {
    MaterialTheme(colorScheme = lensColorScheme(state.dark ?: isSystemInDarkTheme())) {
        val base = LocalViewConfiguration.current
        val slopPx = with(LocalDensity.current) { LensPhysics.TAP_SLOP_DP.dp.toPx() }
        val viewConfiguration = remember(base, slopPx) { LensViewConfiguration(base, slopPx) }
        CompositionLocalProvider(LocalViewConfiguration provides viewConfiguration) {
            BoxWithConstraints(
                Modifier
                    .fillMaxSize()
                    // Headroom above the bar so the lifted lens can rise over its top edge.
                    .padding(top = LensPhysics.LIFT_HEADROOM_DP.dp, bottom = 3.dp, start = 2.dp, end = 2.dp),
            ) {
                val barHeight = maxHeight
                Row(
                    modifier = Modifier.fillMaxSize(),
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    TabsCapsule(
                        state = state,
                        reduceMotion = reduceMotion,
                        onTap = onTap,
                        onPreview = onPreview,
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

@Composable
private fun TabsCapsule(
    state: TabBarState,
    reduceMotion: Boolean,
    onTap: (Int) -> Unit,
    onPreview: (Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = MaterialTheme.colorScheme
    val haptic = LocalHapticFeedback.current
    val density = LocalDensity.current
    val scope = rememberCoroutineScope()
    val currentOnTap by rememberUpdatedState(onTap)
    val currentOnPreview by rememberUpdatedState(onPreview)

    BoxWithConstraints(
        modifier = modifier
            .shadow(8.dp, CircleShape, clip = false)
            .background(colors.surfaceContainer.copy(alpha = 0.95f), CircleShape)
            .padding(horizontal = BarEndPadding),
    ) {
        val count = state.items.size.coerceAtLeast(1)
        val widthPx = constraints.maxWidth.toFloat()
        val tabWidth = widthPx / count
        val tabWidthDp = maxWidth / count
        val heightDp = maxHeight

        val lensX = remember { Animatable(LensPhysics.center(state.selected, tabWidth)) }
        val stretch = remember { Animatable(0f) }
        var holding by remember { mutableStateOf(false) }
        var dragging by remember { mutableStateOf(false) }
        var preview by remember { mutableStateOf<Int?>(null) }
        var holdEndedAt by remember { mutableLongStateOf(0L) }
        val holdProgress by animateFloatAsState(
            targetValue = if (holding) 1f else 0f,
            animationSpec = if (reduceMotion) tween(120) else spring(dampingRatio = 0.7f, stiffness = 500f),
            label = "hold",
        )

        val commitSpec: AnimationSpec<Float> = if (reduceMotion) {
            tween(150)
        } else {
            spring(dampingRatio = LensPhysics.SPRING_DAMPING, stiffness = LensPhysics.SPRING_STIFFNESS)
        }

        // Follow the selected tab (tap, setIndex from Dart, layout change) when not dragging.
        LaunchedEffect(state.selected, tabWidth) {
            if (!dragging) lensX.animateTo(LensPhysics.center(state.selected, tabWidth), commitSpec)
        }

        fun tick() = haptic.performHapticFeedback(HapticFeedbackType.SegmentTick)

        fun tap(index: Int) {
            val now = SystemClock.uptimeMillis()
            if (holding || now - holdEndedAt < 300) return // the hold gesture already committed
            if (index !in state.items.indices) return
            if (index != state.selected) tick()
            state.selected = index
            currentOnTap(index)
        }

        val lensColor = state.lensColor?.let { Color(it) }
            ?: state.accent?.let { Color(it).copy(alpha = 0.22f) }
            ?: colors.secondaryContainer
        val activeColor = state.accent?.let { Color(it) } ?: colors.primary
        val s = stretch.value
        val scaleX = lerp(
            LensPhysics.lensScaleX(s, holding = false, reduceMotion = reduceMotion),
            LensPhysics.lensScaleX(s, holding = true, reduceMotion = reduceMotion),
            holdProgress,
        )
        val scaleY = lerp(
            LensPhysics.lensScaleY(s, holding = false, reduceMotion = reduceMotion),
            LensPhysics.lensScaleY(s, holding = true, reduceMotion = reduceMotion),
            holdProgress,
        )
        val insetPx = with(density) { LensInset.toPx() }
        val sideInsetPx = with(density) { LensSideInset.toPx() }
        val heightPx = constraints.maxHeight.toFloat()
        val liftPx = with(density) { LensPhysics.lensLift(holdProgress, reduceMotion).dp.toPx() }
        val lensW = tabWidth - sideInsetPx * 2
        val lensH = heightPx - insetPx * 2
        val lensShader = remember { if (Build.VERSION.SDK_INT >= 33) LensShader() else null }
        val iconScaleAt: (Int) -> Float = { index ->
            val distance = lensX.value - LensPhysics.center(index, tabWidth)
            lerp(
                LensPhysics.iconScale(distance, tabWidth, holding = false, reduceMotion = reduceMotion),
                LensPhysics.iconScale(distance, tabWidth, holding = true, reduceMotion = reduceMotion),
                holdProgress,
            )
        }
        val lensTransform: Modifier = Modifier
            .graphicsLayer {
                translationX = lensX.value - tabWidth / 2f + sideInsetPx
                translationY = insetPx - liftPx
                this.scaleX = scaleX
                this.scaleY = scaleY
            }
            .size(width = tabWidthDp - LensSideInset * 2, height = heightDp - LensInset * 2)

        /** Capsule of the (scaled, lifted) lens in this Box's coordinates. */
        fun lensRect(): RoundRect {
            val hw = lensW / 2f * scaleX
            val hh = lensH / 2f * scaleY
            val cy = heightPx / 2f - liftPx
            return RoundRect(lensX.value - hw, cy - hh, lensX.value + hw, cy + hh, CornerRadius(hh))
        }

        Box(
            modifier = Modifier
                .fillMaxSize()
                .pointerInput(tabWidth, count) {
                    detectTapGestures(onTap = { tap(LensPhysics.indexAt(it.x, tabWidth, count)) })
                }
                .pointerInput(tabWidth, count) {
                    val tracker = VelocityTracker()
                    var fingerX = 0f
                    var sentDuringDrag: Int? = null
                    var decayJob: Job? = null

                    fun release() {
                        decayJob?.cancel()
                        val idx = LensPhysics.indexAt(fingerX, tabWidth, count)
                        if (idx != state.selected) tick()
                        holdEndedAt = SystemClock.uptimeMillis()
                        holding = false
                        dragging = false
                        preview = null
                        state.selected = idx
                        scope.launch { lensX.animateTo(LensPhysics.center(idx, tabWidth), commitSpec) }
                        scope.launch { stretch.animateTo(0f, tween(180)) }
                        if (sentDuringDrag != idx) currentOnTap(idx)
                    }

                    detectDragGesturesAfterLongPress(
                        onDragStart = { offset: Offset ->
                            haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                            tracker.resetTracking()
                            sentDuringDrag = null
                            fingerX = LensPhysics.clampLens(offset.x, tabWidth, count)
                            holding = true
                            dragging = true
                            scope.launch {
                                lensX.animateTo(
                                    fingerX,
                                    if (reduceMotion) tween(120) else spring(dampingRatio = 0.8f, stiffness = 900f),
                                )
                            }
                        },
                        onDrag = { change, _ ->
                            tracker.addPosition(change.uptimeMillis, change.position)
                            fingerX = LensPhysics.clampLens(change.position.x, tabWidth, count)
                            val velocityDp = tracker.calculateVelocity().x / density.density
                            scope.launch { lensX.snapTo(fingerX) }
                            scope.launch {
                                stretch.snapTo(LensPhysics.stretch(velocityDp, reduceMotion))
                            }
                            // Relax the stretch when the finger stops moving.
                            decayJob?.cancel()
                            decayJob = scope.launch {
                                delay(80)
                                stretch.animateTo(0f, tween(200))
                            }

                            val idx = LensPhysics.indexAt(fingerX, tabWidth, count)
                            if (idx != (preview ?: state.selected)) {
                                tick()
                                preview = idx
                                currentOnPreview(idx)
                                if (state.changePageWhileDragging) {
                                    state.selected = idx
                                    sentDuringDrag = idx
                                    currentOnTap(idx)
                                }
                            }
                        },
                        onDragEnd = { release() },
                        onDragCancel = { release() },
                    )
                },
        ) {
            // Glass body.
            Box(lensTransform.background(lensColor, CircleShape))

            // Icons: base colour everywhere, accent colour only inside the lens, badges on top.
            // The whole layer is refracted by the AGSL lens shader (Android 13+).
            Box(
                Modifier
                    .fillMaxSize()
                    .graphicsLayer {
                        val refraction = LensPhysics.refraction(holdProgress, s, reduceMotion)
                        renderEffect = if (lensShader != null && refraction > 0.05f) {
                            val r = lensRect()
                            lensShader.effect(
                                centerX = (r.left + r.right) / 2f,
                                centerY = (r.top + r.bottom) / 2f,
                                halfWidth = r.width / 2f,
                                halfHeight = r.height / 2f,
                                refractionPx = refraction * density.density,
                                dispersion = LensPhysics.dispersion(holdProgress),
                            )
                        } else {
                            null
                        }
                    },
            ) {
                // Hidden inside the lens, so it can't fringe the active icon.
                val outsideLens = Modifier.drawWithContent {
                    val path = Path().apply { addRoundRect(lensRect()) }
                    clipPath(path, ClipOp.Difference) { this@drawWithContent.drawContent() }
                }
                TabsRow(
                    state.items,
                    colors.onSurfaceVariant,
                    iconScaleAt,
                    badges = false,
                    textStyle = state.textStyle,
                    modifier = outsideLens,
                ) { index ->
                    Modifier.clearAndSetSemantics {
                        role = Role.Tab
                        contentDescription = state.items[index].title
                        selected = index == state.selected
                        state.items[index].badge?.takeIf { it > 0 }?.let { stateDescription = "$it" }
                        onClick { tap(index); true }
                    }
                }
                TabsRow(
                    state.items,
                    activeColor,
                    iconScaleAt,
                    badges = false,
                    textStyle = state.textStyle,
                    active = true,
                    modifier = Modifier.drawWithContent {
                        val path = Path().apply { addRoundRect(lensRect()) }
                        clipPath(path) { this@drawWithContent.drawContent() }
                    },
                )
                TabsRow(state.items, Color.Transparent, iconScaleAt, badges = true, textStyle = state.textStyle)
            }

            // Rim highlight with a prism-like orange / cyan glint.
            val rim = LensPhysics.rimStrength(holdProgress)
            Box(lensTransform.drawBehind { rimHighlight(rim) })
        }
    }
}

/** One row of tab glyphs. [cellSemantics] is only given for the base row. */
@Composable
private fun TabsRow(
    items: List<TabItemData>,
    color: Color,
    iconScaleAt: (Int) -> Float,
    badges: Boolean,
    textStyle: TabTextStyle,
    active: Boolean = false,
    modifier: Modifier = Modifier,
    cellSemantics: ((Int) -> Modifier)? = null,
) {
    Row(modifier.fillMaxSize().then(if (cellSemantics == null) Modifier.clearAndSetSemantics {} else Modifier)) {
        items.forEachIndexed { index, item ->
            TabGlyph(
                item = item,
                color = color,
                textStyle = textStyle,
                active = active,
                iconScale = iconScaleAt(index),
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
    iconScale: Float,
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
            modifier = Modifier.graphicsLayer {
                scaleX = iconScale
                scaleY = iconScale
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

/** Thin bright rim (top brighter) plus an orange / cyan prism glint on the sides. */
private fun DrawScope.rimHighlight(strength: Float) {
    val w = size.width
    val h = size.height
    fun stroke(brush: Brush, widthPx: Float, alpha: Float) {
        val inset = widthPx / 2f
        drawRoundRect(
            brush = brush,
            topLeft = Offset(inset, inset),
            size = Size(w - widthPx, h - widthPx),
            cornerRadius = CornerRadius((h - widthPx) / 2f),
            style = Stroke(width = widthPx),
            alpha = alpha,
        )
    }
    stroke(
        Brush.verticalGradient(
            listOf(Color.White.copy(alpha = 0.85f), Color.White.copy(alpha = 0.12f), Color.White.copy(alpha = 0.45f)),
        ),
        1.dp.toPx(),
        strength,
    )
    stroke(
        Brush.horizontalGradient(
            0f to Color(0xFFFF9E40),
            0.16f to Color.Transparent,
            0.84f to Color.Transparent,
            1f to Color(0xFF59D9FF),
        ),
        1.5.dp.toPx(),
        0.9f * strength,
    )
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

/** 250 ms long press and 8 dp tap slop, as specified for the lens. */
private class LensViewConfiguration(
    private val base: ViewConfiguration,
    private val slopPx: Float,
) : ViewConfiguration by base {
    override val longPressTimeoutMillis: Long get() = LensPhysics.LONG_PRESS_MS
    override val touchSlop: Float get() = slopPx
}
