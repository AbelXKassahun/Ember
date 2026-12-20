package com.abelkassahun.ember

import android.Manifest
import android.app.NotificationManager
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        const val EXTRA_ACTION = "ember_action"
        private const val ASK_NOTIFS = 7

        /** Set while the app is open, so widget taps can tell Flutter to reload. */
        var channel: MethodChannel? = null
    }

    private var launchAction: String? = null
    private var askResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        Reminders.channels(this)
        launchAction = intent?.getStringExtra(EXTRA_ACTION)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ember/native").also {
            it.setMethodCallHandler(::onCall)
        }
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "load" -> result.success(Data.raw(this))
            "save" -> {
                Data.write(this, call.arguments as String)
                Reminders.reschedule(this)
                Widgets.updateAll(this)
                result.success(null)
            }
            "askNotifications" -> askNotifications(result)
            "takeLaunchAction" -> {
                result.success(launchAction)
                launchAction = null
            }
            "pinWidget" -> {
                val cls = when (call.arguments as String) {
                    "pulse" -> PulseWidget::class.java
                    "quit" -> QuitWidget::class.java
                    "momo" -> MomoWidget::class.java
                    else -> TodayWidget::class.java
                }
                val mgr = AppWidgetManager.getInstance(this)
                if (mgr.isRequestPinAppWidgetSupported) mgr.requestPinAppWidget(ComponentName(this, cls), null, null)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun askNotifications(result: MethodChannel.Result) {
        val nm = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            askResult = result
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), ASK_NOTIFS)
        } else {
            result.success(nm.areNotificationsEnabled())
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == ASK_NOTIFS) {
            askResult?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            askResult = null
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.getStringExtra(EXTRA_ACTION)?.let { channel?.invokeMethod("launchAction", it) }
    }

    override fun onDestroy() {
        channel = null
        super.onDestroy()
    }
}
