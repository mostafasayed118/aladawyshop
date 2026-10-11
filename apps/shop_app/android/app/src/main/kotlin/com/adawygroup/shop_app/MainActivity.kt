package com.adawygroup.shop_app

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// TIPS-4 force-update: the Android side of the `shop.app/updater` channel.
// openStore -> ACTION_VIEW market://details?id=<applicationId> (the Play
// Store intent) with an https Play-website fallback when no market app
// answers (devices without GMS). applicationId lives in
// android/app/build.gradle.kts (`com.adawygroup.shop_app`); packageName at
// runtime is the same value. Android-only (mirrors the 2C-2 Android-only
// posture; iOS deferred  disclosed in the TIPS-4 report).
class MainActivity : FlutterActivity() {
    private val updaterChannel = "shop.app/updater"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            updaterChannel
        ).setMethodCallHandler { call, result ->
            if (call.method == "openStore") {
                openStorePage(result)
            } else {
                result.notImplemented()
            }
        }
    }

    private fun openStorePage(result: MethodChannel.Result) {
        val market = Intent(
            Intent.ACTION_VIEW,
            Uri.parse("market://details?id=$packageName")
        )
        val web = Intent(
            Intent.ACTION_VIEW,
            Uri.parse(
                "https://play.google.com/store/apps/details?id=$packageName"
            )
        )
        try {
            startActivity(market)
            result.success(null)
        } catch (e: ActivityNotFoundException) {
            try {
                startActivity(web)
                result.success(null)
            } catch (e: ActivityNotFoundException) {
                result.error("UNAVAILABLE", "no store handler on this device", null)
            }
        }
    }
}
