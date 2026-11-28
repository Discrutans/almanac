package com.discrutans.almanac

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.Display
import android.view.Surface
import android.view.SurfaceView
import android.view.View
import android.view.ViewGroup
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.discrutans.almanac/high_refresh_rate"
        private const val WIDGET_CHANNEL = "com.discrutans.almanac/today_widget"
        private const val OPEN_URL_CHANNEL = "com.discrutans.almanac/open_url"
        private const val SIGNING_CHANNEL = "com.discrutans.almanac/signing"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "enable" -> result.success(enableHighRefreshRate())
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateToday" -> {
                        val title = call.argument<String>("title") ?: "Today"
                        val lines = call.argument<String>("lines") ?: ""
                        val prefs = getSharedPreferences(
                            TodayEventsWidget.PREFS,
                            MODE_PRIVATE,
                        )
                        prefs.edit()
                            .putString(TodayEventsWidget.KEY_TITLE, title)
                            .putString(TodayEventsWidget.KEY_LINES, lines)
                            .apply()
                        TodayEventsWidget.updateAll(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, OPEN_URL_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "open" -> result.success(openExternalUrl(call.arguments as? String))
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SIGNING_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sha1" -> result.success(signingSha1())
                    else -> result.notImplemented()
                }
            }
    }

    private fun signingSha1(): String? {
        return try {
            val digest = MessageDigest.getInstance("SHA-1")
            val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val info = packageManager.getPackageInfo(
                    packageName,
                    PackageManager.GET_SIGNING_CERTIFICATES,
                )
                val signingInfo = info.signingInfo ?: return null
                if (signingInfo.hasMultipleSigners()) {
                    signingInfo.apkContentsSigners
                } else {
                    signingInfo.signingCertificateHistory
                }
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(
                    packageName,
                    PackageManager.GET_SIGNATURES,
                ).signatures
            }
            val bytes = signatures?.firstOrNull()?.toByteArray() ?: return null
            digest.digest(bytes).joinToString(":") { byte ->
                "%02X".format(byte)
            }
        } catch (_: Throwable) {
            null
        }
    }

    private fun openExternalUrl(url: String?): Boolean {
        if (url.isNullOrBlank()) return false
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (_: Throwable) {
            false
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableHighRefreshRate()
    }

    override fun onResume() {
        super.onResume()
        enableHighRefreshRate()
    }

    override fun onFlutterUiDisplayed() {
        super.onFlutterUiDisplayed()
        enableHighRefreshRate()
    }

    private fun enableHighRefreshRate(): Double {
        val display = resolveDisplay() ?: return 60.0
        val bestMode = pickHighestRefreshMode(display)
        val refreshRate = (bestMode?.refreshRate ?: display.refreshRate).toDouble()

        val params = window.attributes
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && bestMode != null) {
            params.preferredDisplayModeId = bestMode.modeId
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            params.preferredRefreshRate = refreshRate.toFloat()
        }
        window.attributes = params
        applySurfaceFrameRate(refreshRate)
        disableFrameRatePowerSavings()
        return refreshRate
    }

    /// Android 15+ иначе может сбросить 120 Гц до 60 ради экономии батареи.
    private fun disableFrameRatePowerSavings() {
        if (Build.VERSION.SDK_INT < 35) return
        try {
            val setter = window.javaClass.methods.firstOrNull { method ->
                method.name == "setFrameRatePowerSavingsBalanced" &&
                    method.parameterTypes.size == 1
            }
            setter?.invoke(window, false)
        } catch (_: Throwable) {
            // Property missing on this SDK / OEM build.
        }
    }

    private fun pickHighestRefreshMode(display: Display): Display.Mode? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return null
        val current = display.mode
        val sameSize = display.supportedModes.filter {
            it.physicalWidth == current.physicalWidth &&
                it.physicalHeight == current.physicalHeight
        }
        return sameSize.maxByOrNull { it.refreshRate }
            ?: display.supportedModes.maxByOrNull { it.refreshRate }
    }

    private fun applySurfaceFrameRate(refreshRate: Double) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        window.decorView.post {
            val surface = findSurfaceView(window.decorView)?.holder?.surface ?: return@post
            if (!surface.isValid) return@post
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                surface.setFrameRate(
                    refreshRate.toFloat(),
                    Surface.FRAME_RATE_COMPATIBILITY_FIXED_SOURCE,
                    Surface.CHANGE_FRAME_RATE_ALWAYS,
                )
            } else {
                surface.setFrameRate(
                    refreshRate.toFloat(),
                    Surface.FRAME_RATE_COMPATIBILITY_FIXED_SOURCE,
                )
            }
        }
    }

    private fun findSurfaceView(view: View): SurfaceView? {
        if (view is SurfaceView) return view
        if (view is ViewGroup) {
            for (i in 0 until view.childCount) {
                findSurfaceView(view.getChildAt(i))?.let { return it }
            }
        }
        return null
    }

    private fun resolveDisplay(): Display? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay
        }
    }
}
