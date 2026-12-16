package com.juncook.jk_bottom_navigation

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.View
import androidx.compose.runtime.Recomposer
import androidx.compose.ui.platform.AndroidUiDispatcher
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.ViewCompositionStrategy
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import androidx.lifecycle.setViewTreeLifecycleOwner
import androidx.savedstate.SavedStateRegistry
import androidx.savedstate.SavedStateRegistryController
import androidx.savedstate.SavedStateRegistryOwner
import androidx.savedstate.setViewTreeSavedStateRegistryOwner
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.platform.PlatformView
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

class NativeTabBarPlatformView(
    context: Context,
    viewId: Int,
    params: Map<String, Any?>,
    messenger: BinaryMessenger,
) : PlatformView, MethodChannel.MethodCallHandler {

    private val state = TabBarState(params)
    private val channel = MethodChannel(messenger, "jk_bottom_navigation_$viewId")
    private val mainHandler = Handler(Looper.getMainLooper())
    private val ownedOwner: OwnedLifecycleOwner?
    private val composeView = ComposeView(context)

    // Our own Recomposer: by default Compose installs a "window recomposer" on the
    // window's content root (the FlutterView), which has no ViewTreeLifecycleOwner under
    // a plain FlutterActivity and crashes. A parent composition context bypasses that.
    private val recomposerScope = CoroutineScope(AndroidUiDispatcher.Main + SupervisorJob())
    private val recomposer = Recomposer(recomposerScope.coroutineContext)

    init {
        channel.setMethodCallHandler(this)

        // Use the activity's owners when it provides both (FlutterFragmentActivity /
        // ComponentActivity); otherwise (plain FlutterActivity) supply our own so Compose
        // never fails with "ViewTreeLifecycleOwner not found".
        val lifecycleOwner: LifecycleOwner
        val savedStateOwner: SavedStateRegistryOwner
        if (context is LifecycleOwner && context is SavedStateRegistryOwner) {
            lifecycleOwner = context
            savedStateOwner = context
            ownedOwner = null
        } else {
            val owner = OwnedLifecycleOwner()
            lifecycleOwner = owner
            savedStateOwner = owner
            ownedOwner = owner
        }
        composeView.setViewTreeLifecycleOwner(lifecycleOwner)
        composeView.setViewTreeSavedStateRegistryOwner(savedStateOwner)
        composeView.setViewCompositionStrategy(ViewCompositionStrategy.DisposeOnDetachedFromWindow)
        recomposerScope.launch { recomposer.runRecomposeAndApplyChanges() }
        composeView.setParentCompositionContext(recomposer)

        val reduceMotion = Settings.Global.getFloat(
            context.contentResolver,
            Settings.Global.ANIMATOR_DURATION_SCALE,
            1f,
        ) == 0f

        composeView.setContent {
            LensTabBar(
                state = state,
                reduceMotion = reduceMotion,
                onTap = { channel.invokeMethod("onTap", it) },
                onPreview = { channel.invokeMethod("onPreview", it) },
                onSearchTap = { channel.invokeMethod("onSearchTap", null) },
                onFrame = { channel.invokeMethod("onLens", it) },
            )
        }
    }

    override fun getView(): View = composeView

    override fun dispose() {
        channel.setMethodCallHandler(null)
        composeView.disposeComposition()
        recomposer.cancel()
        recomposerScope.cancel()
        ownedOwner?.destroy()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            mainHandler.post { onMethodCall(call, result) }
            return
        }
        when (call.method) {
            "setIndex" -> {
                val i = (call.arguments as? Number)?.toInt()
                if (i != null && i in state.items.indices) state.selected = i
                result.success(null)
            }
            "updateItems" -> {
                state.items = TabItemData.parseList(call.arguments)
                if (state.selected >= state.items.size) {
                    state.selected = (state.items.size - 1).coerceAtLeast(0)
                }
                result.success(null)
            }
            "setBadge" -> {
                val i = call.argument<Number>("index")?.toInt()
                if (i != null && i in state.items.indices) {
                    val value = call.argument<Number>("value")?.toInt()
                    state.items = state.items.toMutableList().also { it[i] = it[i].copy(badge = value) }
                }
                result.success(null)
            }
            "setLensColor" -> {
                state.lensColor = TabBarState.argb(call.arguments)
                result.success(null)
            }

            "setAccent" -> {
                state.accent = TabBarState.argb(call.arguments)
                result.success(null)
            }
            "setTextStyle" -> {
                state.textStyle = TabTextStyle.fromMap(call.arguments)
                result.success(null)
            }
            "setBrightness" -> {
                state.dark = call.arguments as? Boolean
                result.success(null)
            }
            "setBackdrop" -> {
                state.backdrop = call.arguments as? Boolean ?: false
                result.success(null)
            }
            "setOptions" -> {
                call.argument<Boolean>("showSearchButton")?.let { state.showSearch = it }
                call.argument<Boolean>("changePageWhileDragging")?.let { state.changePageWhileDragging = it }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }
}

/** Minimal RESUMED lifecycle + saved-state owner for hosts that don't provide one. */
private class OwnedLifecycleOwner : LifecycleOwner, SavedStateRegistryOwner {
    private val registry = LifecycleRegistry(this)
    private val savedStateController = SavedStateRegistryController.create(this)

    override val lifecycle: Lifecycle get() = registry
    override val savedStateRegistry: SavedStateRegistry
        get() = savedStateController.savedStateRegistry

    init {
        savedStateController.performAttach()
        savedStateController.performRestore(null)
        registry.currentState = Lifecycle.State.RESUMED
    }

    fun destroy() {
        registry.currentState = Lifecycle.State.DESTROYED
    }
}
