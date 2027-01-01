package dev.kasvo.kasvo

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.time.LocalDate

private const val STORE = "widgets"

/** Keeps what the app wrote and redraws every widget. */
fun saveWidgets(context: Context, values: Map<String, String>) {
    val edit = context.getSharedPreferences(STORE, Context.MODE_PRIVATE).edit().clear()
    for ((key, value) in values) edit.putString(key, value)
    edit.apply()
    val manager = AppWidgetManager.getInstance(context)
    for (widget in listOf(TodayWidget(), BudgetWidget(), BillWidget())) {
        val ids = manager.getAppWidgetIds(ComponentName(context, widget.javaClass))
        if (ids.isNotEmpty()) widget.onUpdate(context, manager, ids)
    }
}

abstract class InfoWidget(private val key: String, private val title: Int) : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val saved = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        // Today's figure means nothing tomorrow.
        val stale = key == "today" && saved.getString("day", null) != LocalDate.now().toString()
        val views = RemoteViews(context.packageName, R.layout.info_widget)
        views.setTextViewText(
            R.id.title,
            saved.getString("$key.title", null) ?: context.getString(title),
        )
        views.setTextViewText(
            R.id.value,
            if (stale) "••••" else saved.getString("$key.value", null) ?: "••••",
        )
        views.setTextViewText(
            R.id.note,
            if (stale) {
                context.getString(R.string.open_to_see)
            } else {
                saved.getString("$key.note", null) ?: context.getString(R.string.open_to_see)
            },
        )
        val open = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE,
        )
        views.setOnClickPendingIntent(R.id.card, open)
        for (id in ids) manager.updateAppWidget(id, views)
    }
}

class TodayWidget : InfoWidget("today", R.string.widget_today)

class BudgetWidget : InfoWidget("budget", R.string.widget_budget)

class BillWidget : InfoWidget("bill", R.string.widget_bill)
