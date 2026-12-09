package com.sanjay.paynguest

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class PaynGuestWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.paynguest_widget).apply {
                val quote = widgetData.getString("daily_quote", "Home starts here")
                    ?: "Home starts here"
                val latestPg = widgetData.getString("latest_pg", "Tap to explore nearby PGs")
                    ?: "Tap to explore nearby PGs"

                setTextViewText(R.id.widget_quote, "“$quote”")
                setTextViewText(R.id.widget_latest_pg, "Latest: $latestPg")

                val intent = Intent(context, MainActivity::class.java)
                val pendingIntent = PendingIntent.getActivity(
                    context,
                    0,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}

