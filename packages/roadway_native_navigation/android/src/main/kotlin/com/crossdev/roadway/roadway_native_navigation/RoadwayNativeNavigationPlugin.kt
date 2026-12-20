package com.crossdev.roadway.roadway_native_navigation

import android.content.Context
import android.content.res.ColorStateList
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.os.Build
import android.util.Log
import android.view.ContextThemeWrapper
import android.view.Gravity
import android.view.View
import android.widget.LinearLayout
import androidx.appcompat.content.res.AppCompatResources
import com.google.android.material.bottomnavigation.BottomNavigationView
import com.google.android.material.floatingactionbutton.FloatingActionButton
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

class RoadwayNativeNavigationPlugin : FlutterPlugin, NavigationCapabilitiesHostApi {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        binding.platformViewRegistry.registerViewFactory(
            VIEW_TYPE,
            NativeNavigationBarFactory(binding.binaryMessenger),
        )
        NavigationCapabilitiesHostApi.setUp(binding.binaryMessenger, this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        NavigationCapabilitiesHostApi.setUp(binding.binaryMessenger, null)
    }

    override fun getCapabilities(): NavigationCapabilities =
        NavigationCapabilities(
            liquidGlass = false,
            material3Expressive = supportsMaterial3Expressive(),
        )

    internal companion object {
        const val VIEW_TYPE = "roadway_native_navigation/navigation_bar"

        /** Material 3 Expressive is the system design from Android 16 (API 36). */
        fun supportsMaterial3Expressive(sdkInt: Int = Build.VERSION.SDK_INT): Boolean =
            sdkInt >= Build.VERSION_CODES.BAKLAVA
    }
}

/** Decodes the creation params with the Pigeon codec, as a [NavigationBarConfig]. */
@Suppress("UNCHECKED_CAST")
private class NativeNavigationBarFactory(
    private val messenger: BinaryMessenger,
) : PlatformViewFactory(NavigationBarHostApi.codec as MessageCodec<Any>) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val config = args as? NavigationBarConfig
            ?: throw NativeNavigationError("invalid-items", "Native navigation creation params are required.")
        return NativeNavigationBarPlatformView(context, messenger, viewId, config)
    }
}

private class NativeNavigationBarPlatformView(
    private val context: Context,
    private val messenger: BinaryMessenger,
    viewId: Int,
    config: NavigationBarConfig,
) : PlatformView, NavigationBarHostApi {
    private val channelSuffix = viewId.toString()
    private val flutterApi = NavigationBarFlutterApi(messenger, channelSuffix)

    /** Runs the suspending Flutter calls; cancelled when the view is disposed. */
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    private val navigationView = BottomNavigationView(
        if (config.material3Expressive) {
            ContextThemeWrapper(
                context,
                com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar,
            )
        } else {
            context
        },
    )

    /** Floating action buttons require a Material theme. */
    private val actionContext = ContextThemeWrapper(
        context,
        if (config.material3Expressive) {
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar
        } else {
            com.google.android.material.R.style.Theme_Material3_DayNight_NoActionBar
        },
    )
    private val containerView = LinearLayout(context).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
        addView(
            navigationView,
            LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.MATCH_PARENT, 1f),
        )
    }
    private var actionButton: FloatingActionButton? = null
    private var itemCount = 0
    private var isUpdatingItems = false

    init {
        setConfig(config)
        navigationView.setOnItemSelectedListener { menuItem ->
            if (!isUpdatingItems) {
                notifyFlutter { flutterApi.onItemSelected(menuItem.itemId.toLong()) }
            }
            true
        }
        NavigationBarHostApi.setUp(messenger, this, channelSuffix)
    }

    override fun setConfig(config: NavigationBarConfig) {
        val items = config.items
        if (items.isEmpty() || items.size > MAX_ITEMS) {
            throw NativeNavigationError(
                "invalid-items",
                "Native navigation requires between one and $MAX_ITEMS items.",
            )
        }
        val selectedIndex = config.selectedIndex.toInt()
        if (selectedIndex !in items.indices) {
            throw NativeNavigationError("invalid-items", "The selected native navigation item index is invalid.")
        }
        val icons = items.map { it.icon.asDrawable(it.iconBytes) }

        isUpdatingItems = true
        try {
            navigationView.menu.clear()
            items.forEachIndexed { index, item ->
                navigationView.menu.add(0, index, index, item.label).icon = icons[index]
            }
            navigationView.selectedItemId = selectedIndex
        } finally {
            isUpdatingItems = false
        }
        itemCount = items.size
        setAction(config.action)
    }

    override fun setSelectedIndex(index: Long) {
        if (index !in 0 until itemCount) {
            throw NativeNavigationError("invalid-selection", "The native navigation item index is invalid.")
        }
        val itemId = index.toInt()
        if (navigationView.selectedItemId != itemId) {
            navigationView.selectedItemId = itemId
        }
    }

    /** Height of the bar content in dp, without the padding applied for window insets. */
    override fun getPreferredHeight(): Double {
        val width = containerView.width.takeIf { it > 0 }
            ?: context.resources.displayMetrics.widthPixels
        navigationView.measure(
            View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.AT_MOST),
            View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED),
        )
        val contentHeight = navigationView.measuredHeight -
            navigationView.paddingTop - navigationView.paddingBottom
        return (contentHeight / context.resources.displayMetrics.density).toDouble()
    }

    private fun setAction(action: NavigationActionData?) {
        actionButton?.let(containerView::removeView)
        actionButton = null
        if (action == null) return

        val margin = (ACTION_SPACING_DP * context.resources.displayMetrics.density).toInt()
        actionButton = FloatingActionButton(actionContext).apply {
            setImageDrawable(action.icon.asDrawable(action.iconBytes))
            imageTintList = ColorStateList.valueOf(Color.WHITE)
            action.backgroundColor?.let {
                backgroundTintList = ColorStateList.valueOf(it.toInt())
            }
            contentDescription = action.label
            setOnClickListener { notifyFlutter { flutterApi.onActionPressed() } }
        }.also {
            containerView.addView(
                it,
                LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ).apply {
                    marginStart = margin
                    marginEnd = margin
                },
            )
        }
    }

    private fun notifyFlutter(call: suspend () -> Unit) {
        scope.launch {
            try {
                call()
            } catch (e: NativeNavigationError) {
                Log.w(TAG, "Flutter rejected a native navigation event: ${e.code} ${e.message}")
            }
        }
    }

    private fun NavigationIconData?.asDrawable(iconBytes: ByteArray?): Drawable {
        if (iconBytes != null) {
            val bitmap = BitmapFactory.decodeByteArray(iconBytes, 0, iconBytes.size)
                ?: throw NativeNavigationError("invalid-items", "The native navigation image bytes are invalid.")
            return BitmapDrawable(context.resources, bitmap)
        }

        val icon = this
            ?: throw NativeNavigationError("invalid-items", "A native navigation icon is required.")
        return AppCompatResources.getDrawable(context, icon.resourceId)
            ?: throw NativeNavigationError("invalid-items", "The native navigation icon resource is unavailable.")
    }

    override fun getView(): View = containerView

    override fun dispose() {
        NavigationBarHostApi.setUp(messenger, null, channelSuffix)
        scope.cancel()
    }

    private companion object {
        const val TAG = "RoadwayNativeNavigation"
        const val MAX_ITEMS = 5
        const val ACTION_SPACING_DP = 12
    }
}

private val NavigationIconData.resourceId: Int
    get() = when (this) {
        NavigationIconData.HOME -> R.drawable.roadway_native_navigation_ic_home
        NavigationIconData.SEARCH -> R.drawable.roadway_native_navigation_ic_search
        NavigationIconData.FAVORITES -> R.drawable.roadway_native_navigation_ic_favorites
        NavigationIconData.PROFILE -> R.drawable.roadway_native_navigation_ic_profile
        NavigationIconData.ADD -> R.drawable.roadway_native_navigation_ic_add
        NavigationIconData.CHART -> R.drawable.roadway_native_navigation_ic_chart
        NavigationIconData.GROUP -> R.drawable.roadway_native_navigation_ic_group
    }
