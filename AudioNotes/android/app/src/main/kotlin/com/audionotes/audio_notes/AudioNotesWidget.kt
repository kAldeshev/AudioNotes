package com.audionotes.audio_notes

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin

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

/// A button that opens the app straight on voice input.
class AudioNotesVoiceWidget : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) = updateButton(context, appWidgetManager, appWidgetIds, R.layout.widget_voice, R.id.widget_voice_root, "voice")
}

/// A button that opens the app straight on one-line input.
class AudioNotesLineWidget : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) = updateButton(context, appWidgetManager, appWidgetIds, R.layout.widget_line, R.id.widget_line_root, "line")
}

private fun updateButton(
    context: Context,
    appWidgetManager: AppWidgetManager,
    appWidgetIds: IntArray,
    layoutRes: Int,
    rootId: Int,
    mode: String
) {
    for (id in appWidgetIds) {
        val views = buildViews(context, layoutRes)
        views.setOnClickPendingIntent(rootId, buildPendingIntent(context, mode))
        appWidgetManager.updateAppWidget(id, views)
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

// HomeWidget.saveWidgetData writes to its own preferences file, unprefixed.
private fun readTodayCount(context: Context): Int =
    (HomeWidgetPlugin.getData(context).all["widget_today_count"] as? Number)?.toInt() ?: 0

// The mode tells the app which input to open; the URIs differ, so each
// button gets its own PendingIntent.
private fun buildPendingIntent(context: Context, mode: String = "voice"): PendingIntent =
    HomeWidgetLaunchIntent.getActivity(
        context,
        MainActivity::class.java,
        Uri.parse("audionotes://add-task?source=widget&mode=$mode")
    )
