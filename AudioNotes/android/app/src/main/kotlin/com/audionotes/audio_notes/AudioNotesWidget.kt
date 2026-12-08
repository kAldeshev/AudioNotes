package com.audionotes.audio_notes

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent

class AudioNotesSmallWidget : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            updateWidget(context, appWidgetManager, id, R.layout.widget_small)
        }
    }
}

class AudioNotesMediumWidget : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            val views = buildViews(context, R.layout.widget_medium)
            val count = readTodayCount(context)
            val label = context.resources
                .getQuantityString(R.plurals.widget_tasks_today, count, count)
            views.setTextViewText(R.id.widget_task_count, label)
            views.setOnClickPendingIntent(R.id.widget_medium_root, buildPendingIntent(context))
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}

/// Two buttons that open the app straight on voice or one-line input.
class AudioNotesQuickWidget : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            val views = buildViews(context, R.layout.widget_quick)
            views.setOnClickPendingIntent(
                R.id.widget_quick_voice,
                buildPendingIntent(context, "voice")
            )
            views.setOnClickPendingIntent(
                R.id.widget_quick_line,
                buildPendingIntent(context, "line")
            )
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}

private fun updateWidget(
    context: Context,
    appWidgetManager: AppWidgetManager,
    widgetId: Int,
    layoutRes: Int
) {
    val views = buildViews(context, layoutRes)
    views.setOnClickPendingIntent(
        if (layoutRes == R.layout.widget_small) R.id.widget_small_root else R.id.widget_medium_root,
        buildPendingIntent(context)
    )
    appWidgetManager.updateAppWidget(widgetId, views)
}

private fun buildViews(context: Context, layoutRes: Int): RemoteViews =
    RemoteViews(context.packageName, layoutRes)

private fun readTodayCount(context: Context): Int {
    val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
    // home_widget stores values with a "flutter." prefix
    return prefs.getInt("flutter.widget_today_count", 0)
}

// The mode tells the app which input to open; the URIs differ, so each
// button gets its own PendingIntent.
private fun buildPendingIntent(context: Context, mode: String = "voice"): PendingIntent =
    HomeWidgetLaunchIntent.getActivity(
        context,
        MainActivity::class.java,
        Uri.parse("audionotes://add-task?source=widget&mode=$mode")
    )
