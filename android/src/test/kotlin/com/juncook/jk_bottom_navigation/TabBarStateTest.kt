package com.juncook.jk_bottom_navigation

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class TabBarStateTest {
    @Test
    fun argbAboveIntMaxComesBackAsTheSameBits() {
        // StandardMessageCodec sends 0xFF112233 as a Long.
        assertEquals(0xFF112233.toInt(), TabBarState.argb(0xFF112233L))
        assertNull(TabBarState.argb(null))
    }

    @Test
    fun textStyleKeepsDefaultsForUnsetFields() {
        val style = TabTextStyle.fromMap(null)
        assertEquals(11f, style.size.value, 0f)
        assertEquals(600, style.weight.weight)
        assertNull(style.fontFamily)
        val set = TabTextStyle.fromMap(mapOf("fontSize" to 14.0, "fontWeight" to 700, "italic" to true))
        assertEquals(14f, set.size.value, 0f)
        assertEquals(700, set.weight.weight)
    }

    @Test
    fun itemsParseAndSkipBadEntries() {
        val items = TabItemData.parseList(
            listOf(
                mapOf("title" to "A", "androidIcon" to "chat", "badge" to 3),
                "not a map",
                mapOf("title" to "B"),
            ),
        )
        assertEquals(2, items.size)
        assertEquals("chat", items[0].icon)
        assertEquals(3, items[0].badge)
        assertEquals("", items[1].icon)
        assertNull(items[1].badge)
    }
}
