package com.midknight.nudge

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews

class RemindersSummaryWidgetProvider : AppWidgetProvider() {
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
            val todayTotal = payload.optInt("todayTotal", 0)
            val tomorrowPending = payload.optInt("tomorrowPending", 0)
            val dateLabel = payload.optString("dateLabel", "")
            val title = if (dateLabel.isNotBlank()) "NUDGE · $dateLabel" else "NUDGE"
            val todayLabel = labels?.optString("todayLabel").takeUnless { it.isNullOrBlank() }
                ?: "Today"
            val pendingLabel = labels?.optString("pendingTomorrowLabel").takeUnless { it.isNullOrBlank() }
                ?: "Pending tomorrow"
            val remindersBtn = labels?.optString("remindersBtn").takeUnless { it.isNullOrBlank() }
                ?: "Reminders"
            val newBtn = labels?.optString("newBtn").takeUnless { it.isNullOrBlank() }
                ?: "New"

            for (appWidgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, R.layout.widget_reminders_summary)
                views.setTextViewText(R.id.widget_summary_title, title)
                views.setTextViewText(R.id.widget_summary_today_count, todayTotal.toString())
                views.setTextViewText(R.id.widget_summary_today_label, todayLabel)
                views.setTextViewText(R.id.widget_summary_tomorrow_count, tomorrowPending.toString())
                views.setTextViewText(R.id.widget_summary_tomorrow_label, pendingLabel)
                views.setTextViewText(R.id.widget_summary_reminders_btn, remindersBtn)
                views.setTextViewText(R.id.widget_summary_new_btn, "+ $newBtn")

                views.setOnClickPendingIntent(
                    R.id.widget_summary_today_tile,
                    NudgeWidgetStore.actionPendingIntent(
                        context,
                        NudgeWidgetStore.ACTION_OPEN_AGENDA,
                        600 + appWidgetId
                    )
                )
                views.setOnClickPendingIntent(
                    R.id.widget_summary_tomorrow_tile,
                    NudgeWidgetStore.actionPendingIntent(
                        context,
                        NudgeWidgetStore.ACTION_TOMORROW_REMINDERS,
                        700 + appWidgetId
                    )
                )
                views.setOnClickPendingIntent(
                    R.id.widget_summary_reminders_btn,
                    NudgeWidgetStore.actionPendingIntent(
                        context,
                        NudgeWidgetStore.ACTION_TOMORROW_REMINDERS,
                        800 + appWidgetId
                    )
                )
                views.setOnClickPendingIntent(
                    R.id.widget_summary_new_btn,
                    NudgeWidgetStore.actionPendingIntent(
                        context,
                        NudgeWidgetStore.ACTION_NEW_APPOINTMENT,
                        900 + appWidgetId
                    )
                )

                manager.updateAppWidget(appWidgetId, views)
            }
        }
    }
}
