package com.crossdev.roadway.roadway_native_navigation

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/*
 * Run with `./gradlew testDebugUnitTest` from a host application's `android/` directory.
 */

internal class RoadwayNativeNavigationPluginTest {
    @Test
    fun supportsMaterial3Expressive_fromAndroid16() {
        assertFalse(RoadwayNativeNavigationPlugin.supportsMaterial3Expressive(35))
        assertTrue(RoadwayNativeNavigationPlugin.supportsMaterial3Expressive(36))
    }

    @Test
    fun getCapabilities_neverReportsLiquidGlass() {
        // Unit tests run against android.jar stubs, where SDK_INT is 0.
        assertEquals(
            NavigationCapabilities(liquidGlass = false, material3Expressive = false),
            RoadwayNativeNavigationPlugin().getCapabilities(),
        )
    }
}
