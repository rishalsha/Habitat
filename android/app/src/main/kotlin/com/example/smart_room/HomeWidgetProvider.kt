package com.example.smart_room

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.util.Log
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundReceiver
import es.antonborri.home_widget.HomeWidgetProvider

import org.json.JSONObject

class AppWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        Log.d("HabitatWidget", "onUpdate called for widgetIds: ${appWidgetIds.joinToString()}")

        appWidgetIds.forEach { widgetId ->
            val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)

            val layoutId = context.resources.getIdentifier("home_widget", "layout", context.packageName)
            val widgetLabelId = context.resources.getIdentifier("widget_title", "id", context.packageName)
            val widgetIconId = context.resources.getIdentifier("widget_button", "id", context.packageName)
            val widgetRootId = context.resources.getIdentifier("widget_container", "id", context.packageName)

            Log.d("HabitatWidget", "Resources for widget $widgetId: layoutId=$layoutId, widgetRootId=$widgetRootId")

            if (layoutId == 0 || widgetRootId == 0) {
                Log.e("HabitatWidget", "Could not find required resource IDs. Aborting widget update for $widgetId.")
                return@forEach
            }

            val views = RemoteViews(context.packageName, layoutId).apply {
                val relayName = prefs.getString("widget_relay_name_$widgetId", "Not Configured")
                val relayIsOn = prefs.getBoolean("widget_relay_state_$widgetId", false)

                setTextViewText(widgetLabelId, relayName)

                val bulbOnId = context.resources.getIdentifier("ic_bulb_on", "drawable", context.packageName)
                val bulbOffId = context.resources.getIdentifier("ic_bulb_off", "drawable", context.packageName)
                val iconResId = if (relayIsOn) bulbOnId else bulbOffId
                setImageViewResource(widgetIconId, iconResId)

                val relayJson = prefs.getString("widget_relay_json_$widgetId", null)
                if (relayJson != null) {
                    val relayInfo = JSONObject(relayJson)
                    val deviceId = relayInfo.getString("deviceId")
                    val powerIndex = relayInfo.getInt("powerIndex")

                    val intent = Intent(context, HomeWidgetBackgroundReceiver::class.java).apply {
                        action = "es.antonborri.home_widget.action.BACKGROUND"
                        data = Uri.parse("myapp://toggle?device=$deviceId&relay=$powerIndex")
                    }
                    val pendingIntent = PendingIntent.getBroadcast(context, widgetId, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
                    setOnClickPendingIntent(widgetIconId, pendingIntent)
                }
            }
            appWidgetManager.updateAppWidget(widgetId, views)
            Log.d("HabitatWidget", "updateAppWidget successfully called for widget $widgetId")
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        Log.d("HabitatWidget", "onReceive called with action: ${intent.action} and data: ${intent.data}")
        super.onReceive(context, intent)
    }
}