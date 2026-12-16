package com.juncook.jk_bottom_navigation

import android.graphics.BitmapFactory
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.sp

data class TabItemData(
    val title: String,
    val icon: String,
    /** Flutter-rasterised template icon (alpha only, tinted by the bar); replaces [icon] when set. */
    val iconImage: ImageBitmap?,
    /** Active-state icon, drawn inside the lens; falls back to [iconImage]. */
    val selectedIconImage: ImageBitmap?,
    val badge: Int?,
) {
    companion object {
        fun fromMap(map: Map<*, *>): TabItemData = TabItemData(
            title = map["title"] as? String ?: "",
            icon = map["androidIcon"] as? String ?: "",
            iconImage = decodeIcon(map["iconPng"]),
            selectedIconImage = decodeIcon(map["selectedIconPng"]),
            badge = (map["badge"] as? Number)?.toInt(),
        )

        private fun decodeIcon(raw: Any?): ImageBitmap? {
            val bytes = raw as? ByteArray ?: return null
            if (bytes.isEmpty()) return null
            return BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.asImageBitmap()
        }

        fun parseList(raw: Any?): List<TabItemData> =
            (raw as? List<*>)?.mapNotNull { (it as? Map<*, *>)?.let(::fromMap) } ?: emptyList()
    }
}

/** Label style sent from Dart's `TextStyle`; a `null` field keeps the default. */
data class TabTextStyle(
    val fontSize: Float? = null,
    val fontWeight: Int? = null,
    val italic: Boolean = false,
    val letterSpacing: Float? = null,
    val fontFamily: String? = null,
) {
    val size: TextUnit get() = (fontSize ?: 11f).sp
    val weight: FontWeight get() = FontWeight((fontWeight ?: 600).coerceIn(1, 1000))
    val style: FontStyle get() = if (italic) FontStyle.Italic else FontStyle.Normal
    val spacing: TextUnit get() = letterSpacing?.sp ?: TextUnit.Unspecified
    val family: FontFamily? get() = when (val f = fontFamily?.takeIf { it.isNotBlank() }) {
        null -> null
        "sans-serif" -> FontFamily.SansSerif
        "serif" -> FontFamily.Serif
        "monospace" -> FontFamily.Monospace
        "cursive" -> FontFamily.Cursive
        else -> FontFamily(android.graphics.Typeface.create(f, android.graphics.Typeface.NORMAL))
    }

    companion object {
        fun fromMap(raw: Any?): TabTextStyle {
            val m = raw as? Map<*, *> ?: return TabTextStyle()
            return TabTextStyle(
                fontSize = (m["fontSize"] as? Number)?.toFloat(),
                fontWeight = (m["fontWeight"] as? Number)?.toInt(),
                italic = m["italic"] as? Boolean ?: false,
                letterSpacing = (m["letterSpacing"] as? Number)?.toFloat(),
                fontFamily = m["fontFamily"] as? String,
            )
        }
    }
}

/** Compose state, mutated on the main thread from the method channel. */
class TabBarState(params: Map<String, Any?>) {
    var items by mutableStateOf(TabItemData.parseList(params["items"]))
    var selected by mutableStateOf((params["index"] as? Number)?.toInt() ?: 0)
    var accent by mutableStateOf(argb(params["accentColor"]))
    var lensColor by mutableStateOf(argb(params["lensColor"]))
    var textStyle by mutableStateOf(TabTextStyle.fromMap(params["textStyle"]))
    /** Brightness chosen by Dart; `null` follows the system. */
    var dark by mutableStateOf(params["dark"] as? Boolean)
    /** Whether Flutter frosts and refracts the page behind this view, so the bar can be glass. */
    var backdrop by mutableStateOf(params["backdrop"] as? Boolean ?: false)
    var showSearch by mutableStateOf(params["showSearchButton"] as? Boolean ?: false)
    var changePageWhileDragging by mutableStateOf(params["changePageWhileDragging"] as? Boolean ?: false)

    companion object {
        /** StandardMessageCodec sends ARGB above Int.MAX_VALUE as Long. */
        fun argb(raw: Any?): Int? = (raw as? Number)?.toLong()?.toInt()
    }
}
