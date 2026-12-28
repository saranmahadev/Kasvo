package dev.kasvo.kasvo

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Build
import android.service.quicksettings.TileService
import android.widget.RemoteViews

private fun quickAdd(context: Context): Intent =
    Intent(context, MainActivity::class.java)
        .putExtra(EXTRA_OPEN, "add")
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)

private fun pending(context: Context): PendingIntent =
    PendingIntent.getActivity(
        context,
        1,
        quickAdd(context),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

/** A button only: the home screen is outside the app lock. */
class AddWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val views = RemoteViews(context.packageName, R.layout.add_widget)
        views.setOnClickPendingIntent(R.id.add, pending(context))
        manager.updateAppWidget(ids, views)
    }
}

class AddTile : TileService() {
    override fun onClick() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startActivityAndCollapse(pending(this))
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(quickAdd(this))
        }
    }
}
