package com.audionotes.audio_notes

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews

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
            val label = if (count == 1) "1 task today" else "$count tasks today"
            views.setTextViewText(R.id.widget_task_count, label)
            views.setOnClickPendingIntent(R.id.widget_medium_root, buildPendingIntent(context))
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

private fun buildPendingIntent(context: Context): PendingIntent {
    val intent = Intent(Intent.ACTION_VIEW, Uri.parse("audionotes://add-task?source=widget")).apply {
        setPackage(context.packageName)
        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
    }
    return PendingIntent.getActivity(
        context,
        0,
        intent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )
}
