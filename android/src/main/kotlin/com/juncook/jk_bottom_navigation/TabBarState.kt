package com.juncook.jk_bottom_navigation

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue

data class TabItemData(
    val title: String,
    val icon: String,
    val badge: Int?,
) {
    companion object {
        fun fromMap(map: Map<*, *>): TabItemData = TabItemData(
            title = map["title"] as? String ?: "",
            icon = map["androidIcon"] as? String ?: "",
            badge = (map["badge"] as? Number)?.toInt(),
        )

        fun parseList(raw: Any?): List<TabItemData> =
            (raw as? List<*>)?.mapNotNull { (it as? Map<*, *>)?.let(::fromMap) } ?: emptyList()
    }
}

/** Compose state, mutated on the main thread from the method channel. */
class TabBarState(params: Map<String, Any?>) {
    var items by mutableStateOf(TabItemData.parseList(params["items"]))
    var selected by mutableStateOf((params["index"] as? Number)?.toInt() ?: 0)
    var accent by mutableStateOf(argb(params["accentColor"]))
    var showSearch by mutableStateOf(params["showSearchButton"] as? Boolean ?: false)
    var changePageWhileDragging by mutableStateOf(params["changePageWhileDragging"] as? Boolean ?: false)

    companion object {
        /** StandardMessageCodec sends ARGB above Int.MAX_VALUE as Long. */
        fun argb(raw: Any?): Int? = (raw as? Number)?.toLong()?.toInt()
    }
}
