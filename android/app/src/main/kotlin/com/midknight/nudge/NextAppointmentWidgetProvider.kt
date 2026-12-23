package com.midknight.nudge

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.view.View
import android.widget.RemoteViews

class NextAppointmentWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }

    companion object {
        fun updateWidgets(
            context: Context,
            manager: AppWidgetManager,
            appWidgetIds: IntArray
        ) {
            val payload = NudgeWidgetStore.readPayload(context)
            val labels = payload.optJSONObject("labels")
            val next = payload.optJSONObject("next")
            val emptyLabel = labels?.optString("emptyToday").takeUnless { it.isNullOrBlank() }
                ?: context.getString(R.string.widget_next_label)
            val nextBadge = labels?.optString("nextBadge").takeUnless { it.isNullOrBlank() }
                ?: "NEXT"

            for (appWidgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, R.layout.widget_next_appointment)
                views.setTextViewText(R.id.widget_next_badge, nextBadge)
                if (next != null) {
                    val time = next.optString("time", "")
                    val title = next.optString("title", "Nudge")
                    val client = next.optString("client", "")
                    val confirmed = next.optBoolean("confirmed", false)
                    views.setTextViewText(
                        R.id.widget_next_time,
                        if (confirmed) "$time  ✓" else time
                    )
                    views.setTextViewText(R.id.widget_next_title, title)
                    views.setTextViewText(R.id.widget_next_client, client)
                    views.setViewVisibility(R.id.widget_next_client, View.VISIBLE)
                } else {
                    views.setTextViewText(
                        R.id.widget_next_time,
                        payload.optString("dateLabel", "")
                    )
                    views.setTextViewText(R.id.widget_next_title, emptyLabel)
                    views.setViewVisibility(R.id.widget_next_client, View.GONE)
                }

                views.setOnClickPendingIntent(
                    R.id.widget_next_body,
                    NudgeWidgetStore.actionPendingIntent(
                        context,
                        NudgeWidgetStore.ACTION_OPEN_AGENDA,
                        100 + appWidgetId
                    )
                )
                views.setOnClickPendingIntent(
                    R.id.widget_next_add_btn,
                    NudgeWidgetStore.actionPendingIntent(
                        context,
                        NudgeWidgetStore.ACTION_NEW_APPOINTMENT,
                        200 + appWidgetId
                    )
                )
                manager.updateAppWidget(appWidgetId, views)
            }
        }
    }
}
