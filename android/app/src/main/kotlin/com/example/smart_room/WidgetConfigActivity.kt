package com.example.smart_room

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class WidgetConfigActivity : FlutterActivity() {
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private lateinit var methodChannel: MethodChannel

    companion object {
        const val CHANNEL = "com.example.habitat/widget_config"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel.setMethodCallHandler { call, result ->
            if (call.method == "close") {
                val widgetId = call.argument<Int>("widgetId")
                val relayName = call.argument<String>("relayName")
                val isOn = call.argument<Boolean>("isOn")
                val relayJson = call.argument<String>("relayJson")

                if (widgetId != null && relayName != null && isOn != null && relayJson != null) {
                    // Get SharedPreferences and its editor
                    val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
                    val editor = prefs.edit()

                    // Save the data
                    editor.putString("widget_relay_json_$widgetId", relayJson)
                    editor.putString("widget_relay_name_$widgetId", relayName)
                    editor.putBoolean("widget_relay_state_$widgetId", isOn)
                    
                    // Use commit() to save synchronously
                    val success = editor.commit()

                    // DEBUGGING: Log the result of the commit and the value read back
                    println("HabitatWidget: Prefs commit successful: $success")
                    val savedName = prefs.getString("widget_relay_name_$widgetId", "null")
                    println("HabitatWidget: Saved relay name for widget $widgetId -> $savedName")

                    // Manually trigger an update for the specific widget
                    val intent = Intent(context, AppWidgetProvider::class.java).apply {
                        action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                        putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, intArrayOf(widgetId))
                    }
                    context.sendBroadcast(intent)

                    // Set the result for the launcher
                    val resultValue = Intent().apply {
                        putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
                    }
                    setResult(Activity.RESULT_OK, resultValue)
                } else {
                    setResult(Activity.RESULT_CANCELED)
                }
                finish()
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        // Read the widget ID as early as possible.
        appWidgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID

        super.onCreate(savedInstanceState)

        // Set the default result to CANCELED.
        // This is important in case the user backs out.
        val resultValue = Intent().apply {
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
        }
        setResult(Activity.RESULT_CANCELED, resultValue)
    }

    override fun getInitialRoute(): String {
        // Also read the ID here to be absolutely sure we pass the correct one to Flutter,
        // avoiding any potential lifecycle race conditions with onCreate.
        val intentWidgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID
        return "/widget-config?widgetId=$intentWidgetId"
    }
}