package com.example.muslim

import android.app.AlarmManager
import android.content.ComponentName
import android.os.Build
import android.view.View
import java.util.Calendar
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

class MyHomeWidgetProvider : HomeWidgetProvider() {
    private data class Slot(val panel: Int, val label: Int, val clock: Int)

    private val slots = listOf(
        Slot(R.id.widget_slot_1, R.id.widget_label_1, R.id.widget_clock_1),
        Slot(R.id.widget_slot_2, R.id.widget_label_2, R.id.widget_clock_2),
        Slot(R.id.widget_slot_3, R.id.widget_label_3, R.id.widget_clock_3),
        Slot(R.id.widget_slot_4, R.id.widget_label_4, R.id.widget_clock_4),
        Slot(R.id.widget_slot_5, R.id.widget_label_5, R.id.widget_clock_5)
    )

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val views = RemoteViews(context.packageName, R.layout.home_widget_layout)
        val now = Date()
        val zone = widgetData.getString("prayerZone", null)?.let { TimeZone.getTimeZone(it) }
            ?: TimeZone.getDefault()
        val day = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply { timeZone = zone }.format(now)
        val time = SimpleDateFormat("HH:mm", Locale.US).apply { timeZone = zone }.format(now)
        val times = runCatching {
            JSONObject(widgetData.getString("prayerSchedule", "{}") ?: "{}").optJSONArray(day)
        }.getOrNull()?.takeIf { it.length() == slots.size }
        val english = widgetData.getString("language", "ar") == "en"
        val labels = if (english) listOf("Fajr", "Dhuhr", "Asr", "Maghrib", "Isha")
                     else listOf("الفجر", "الظهر", "العصر", "المغرب", "العشاء")
        val next = slots.indices.firstOrNull { (times?.optString(it) ?: "") > time }
        val prompt = if (english) "Open Muslim to update times" else "افتح مُسْلِم لتحديث المواقيت"
        views.setTextViewText(R.id.widget_title, prompt)
        views.setViewVisibility(R.id.widget_title, if (times == null) View.VISIBLE else View.GONE)
        views.setViewVisibility(R.id.widget_times, if (times == null) View.GONE else View.VISIBLE)

        // Slot order follows the app language, independently of the launcher's locale.
        val ordered = if (english) slots else slots.asReversed()
        val nextInk = 0xFF073C32.toInt()
        ordered.forEachIndexed { i, slot ->
            views.setTextViewText(slot.label, labels[i])
            views.setTextViewText(slot.clock, times?.optString(i, "--:--") ?: "--:--")
            views.setTextColor(slot.label, if (i == next) nextInk else 0xFFE4F8EF.toInt())
            views.setTextColor(slot.clock, if (i == next) nextInk else 0xFFFFFFFF.toInt())
            views.setInt(slot.panel, "setBackgroundResource", if (i == next) R.drawable.widget_next else 0)
        }

        val intent = Intent(context, MainActivity::class.java)
        val pendingIntent = PendingIntent.getActivity(
            context, 0, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        views.setOnClickPendingIntent(R.id.widget_container, pendingIntent)
        appWidgetManager.updateAppWidget(appWidgetIds, views)

        // Keep the system's periodic refresh as a fallback. One non-waking
        // alarm advances every instance together, even with prayer alerts off.
        if (appWidgetIds.isNotEmpty()) {
            val clock = next?.let { times?.optString(it) }
            val boundary = Calendar.getInstance(zone).apply {
                timeInMillis = now.time
                if (clock == null) add(Calendar.DAY_OF_MONTH, 1)
                set(Calendar.HOUR_OF_DAY, clock?.substringBefore(':')?.toIntOrNull() ?: 0)
                set(Calendar.MINUTE, clock?.substringAfter(':')?.toIntOrNull() ?: 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            if (boundary.timeInMillis > now.time) schedule(context, boundary.timeInMillis)
        }
    }

    private fun refreshIntent(context: Context) = PendingIntent.getBroadcast(
        context, 0, Intent(context, MyHomeWidgetProvider::class.java).setAction(REFRESH),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
    )

    private fun schedule(context: Context, at: Long) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        val refresh = refreshIntent(context)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
            try {
                alarms.setExact(AlarmManager.RTC, at, refresh)
                return
            } catch (_: SecurityException) {
                // Access can be revoked between checking and scheduling.
            }
        }
        alarms.set(AlarmManager.RTC, at, refresh)
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            REFRESH, Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED, Intent.ACTION_MY_PACKAGE_REPLACED -> {
                val manager = AppWidgetManager.getInstance(context)
                val ids = manager.getAppWidgetIds(ComponentName(context, javaClass))
                if (ids.isNotEmpty()) onUpdate(context, manager, ids)
            }
            else -> super.onReceive(context, intent)
        }
    }

    override fun onDisabled(context: Context) {
        context.getSystemService(AlarmManager::class.java)?.cancel(refreshIntent(context))
        super.onDisabled(context)
    }

    private companion object {
        const val REFRESH = "com.example.muslim.REFRESH_PRAYER_WIDGET"
    }
}
