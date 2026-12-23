package com.midknight.nudge

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.view.View
import android.widget.RemoteViews

class TodayAgendaWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }

    companion object {
        private val ROW_IDS = intArrayOf(
            R.id.widget_row_0,
            R.id.widget_row_1,
            R.id.widget_row_2,
            R.id.widget_row_3,
            R.id.widget_row_4
        )
        private val TIME_IDS = intArrayOf(
            R.id.widget_row_0_time,
            R.id.widget_row_1_time,
            R.id.widget_row_2_time,
            R.id.widget_row_3_time,
            R.id.widget_row_4_time
        )
        private val TEXT_IDS = intArrayOf(
            R.id.widget_row_0_text,
            R.id.widget_row_1_text,
            R.id.widget_row_2_text,
            R.id.widget_row_3_text,
            R.id.widget_row_4_text
        )
        private val STATUS_IDS = intArrayOf(
            R.id.widget_row_0_status,
            R.id.widget_row_1_status,
            R.id.widget_row_2_status,
            R.id.widget_row_3_status,
            R.id.widget_row_4_status
        )

        fun updateWidgets(
            context: Context,
            manager: AppWidgetManager,
            appWidgetIds: IntArray
        ) {
            val payload = NudgeWidgetStore.readPayload(context)
            val labels = payload.optJSONObject("labels")
            val items = payload.optJSONArray("items")
            val titleText = labels?.optString("todayTitle").takeUnless { it.isNullOrBlank() }
                ?: context.getString(R.string.widget_today_label)
            val emptyText = labels?.optString("emptyToday").takeUnless { it.isNullOrBlank() }
                ?: "No appointments today"
            val dateLabel = payload.optString("dateLabel", "")
            val todayTotal = payload.optInt("todayTotal", 0)
            val confirmed = payload.optInt("todayConfirmed", 0)
            val remindersBtn = labels?.optString("remindersBtn").takeUnless { it.isNullOrBlank() }
                ?: "Reminders"
            val newBtn = labels?.optString("newBtn").takeUnless { it.isNullOrBlank() }
                ?: "New"

            for (appWidgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, R.layout.widget_today_agenda)
                views.setTextViewText(R.id.widget_today_title, titleText)
                views.setTextViewText(
                    R.id.widget_today_subtitle,
                    if (dateLabel.isNotEmpty()) "$dateLabel · $confirmed/$todayTotal ✓" else "$confirmed/$todayTotal ✓"
                )
                views.setTextViewText(R.id.widget_today_reminders_btn, remindersBtn)
                views.setTextViewText(R.id.widget_today_new_btn, "+ $newBtn")

                val count = items?.length() ?: 0
                if (count == 0) {
                    views.setViewVisibility(R.id.widget_today_empty, View.VISIBLE)
                    views.setTextViewText(R.id.widget_today_empty, emptyText)
                    views.setViewVisibility(R.id.widget_today_list, View.GONE)
                } else {
                    views.setViewVisibility(R.id.widget_today_empty, View.GONE)
                    views.setViewVisibility(R.id.widget_today_list, View.VISIBLE)
                    for (i in 0 until 5) {
                        val item = if (i < count) items?.optJSONObject(i) else null
                        if (item == null) {
                            views.setViewVisibility(ROW_IDS[i], View.GONE)
                        } else {
                            views.setViewVisibility(ROW_IDS[i], View.VISIBLE)
                            views.setTextViewText(TIME_IDS[i], item.optString("time", ""))
                            val itemTitle = item.optString("title", "")
                            val itemClient = item.optString("client", "")
                            val line = if (itemClient.isNotBlank() && itemClient != itemTitle) {
                                "$itemTitle · $itemClient"
                            } else {
                                itemTitle
                            }
                            views.setTextViewText(TEXT_IDS[i], line)
                            views.setTextViewText(
                                STATUS_IDS[i],
                                if (item.optBoolean("confirmed", false)) "✓" else "•"
                            )
                        }
                    }
                }

                val openAgenda = NudgeWidgetStore.actionPendingIntent(
                    context,
                    NudgeWidgetStore.ACTION_OPEN_AGENDA,
                    300 + appWidgetId
                )
                val newAppt = NudgeWidgetStore.actionPendingIntent(
                    context,
                    NudgeWidgetStore.ACTION_NEW_APPOINTMENT,
                    400 + appWidgetId
                )
                val reminders = NudgeWidgetStore.actionPendingIntent(
                    context,
                    NudgeWidgetStore.ACTION_TOMORROW_REMINDERS,
                    500 + appWidgetId
                )
                views.setOnClickPendingIntent(R.id.widget_today_header, openAgenda)
                views.setOnClickPendingIntent(R.id.widget_today_empty, openAgenda)
                views.setOnClickPendingIntent(R.id.widget_today_list, openAgenda)
                views.setOnClickPendingIntent(R.id.widget_today_add_btn, newAppt)
                views.setOnClickPendingIntent(R.id.widget_today_new_btn, newAppt)
                views.setOnClickPendingIntent(R.id.widget_today_reminders_btn, reminders)

                manager.updateAppWidget(appWidgetId, views)
            }
        }
    }
}
