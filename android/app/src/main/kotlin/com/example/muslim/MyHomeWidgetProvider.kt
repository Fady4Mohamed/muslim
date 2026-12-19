package com.example.muslim

import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class MyHomeWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (widgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.home_widget_layout)
            
            val now = Date()
            val zone = widgetData.getString("prayerZone", null)?.let { TimeZone.getTimeZone(it) } ?: TimeZone.getDefault()
            val day = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply { timeZone = zone }.format(now)
            val time = SimpleDateFormat("HH:mm", Locale.US).apply { timeZone = zone }.format(now)
            val times = runCatching {
                JSONObject(widgetData.getString("prayerSchedule", "{}") ?: "{}").optJSONArray(day)
            }.getOrNull()
            val ids = listOf(R.id.fajr_time, R.id.dhuhr_time, R.id.asr_time, R.id.maghrib_time, R.id.isha_time)
            val english = widgetData.getString("language", "ar") == "en"
            val labels = if (english) listOf("Fajr", "Dhuhr", "Asr", "Maghrib", "Isha") else listOf("الفجر", "الظهر", "العصر", "المغرب", "العشاء")
            val next = ids.indices.firstOrNull { (times?.optString(it) ?: "") > time }
            val title = if (english) "Prayer times" else "مواقيت الصلاة"
            val prompt = if (english) "Open Muslim to update times" else "افتح مُسْلِم لتحديث المواقيت"
            views.setTextViewText(R.id.widget_title, if (times == null) prompt else "$title  •  $day")
            ids.forEachIndexed { i, id ->
                val value = times?.optString(i, "--:--") ?: "--:--"
                val slot = if (english) ids.reversed()[i] else id
                views.setTextViewText(slot, "${labels[i]}\n$value")
                views.setTextColor(slot, if (i == next) 0xFFFFDEA1.toInt() else 0xFFFFFFFF.toInt())
            }

            // Set click intent to open the app
            val intent = Intent(context, MainActivity::class.java)
            val pendingIntent = PendingIntent.getActivity(
                context, 0, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_container, pendingIntent)
            
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}