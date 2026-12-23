package com.midknight.nudge

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONObject

object NudgeWidgetStore {
    const val PREFS_NAME = "nudge_widgets"
    const val KEY_PAYLOAD = "payload_json"

    const val EXTRA_WIDGET_ACTION = "nudge_widget_action"
    const val ACTION_OPEN_AGENDA = "open_agenda"
    const val ACTION_NEW_APPOINTMENT = "new_appointment"
    const val ACTION_TOMORROW_REMINDERS = "tomorrow_reminders"

    fun savePayload(context: Context, payloadJson: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_PAYLOAD, payloadJson)
            .apply()
        refreshAll(context)
    }

    fun clearPayload(context: Context) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .remove(KEY_PAYLOAD)
            .apply()
        refreshAll(context)
    }

    fun readPayload(context: Context): JSONObject {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_PAYLOAD, null)
        return try {
            if (raw.isNullOrBlank()) JSONObject() else JSONObject(raw)
        } catch (_: Exception) {
            JSONObject()
        }
    }

    fun refreshAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val providers = listOf(
            NextAppointmentWidgetProvider::class.java to { ids: IntArray ->
                NextAppointmentWidgetProvider.updateWidgets(context, manager, ids)
            },
            TodayAgendaWidgetProvider::class.java to { ids: IntArray ->
                TodayAgendaWidgetProvider.updateWidgets(context, manager, ids)
            },
            RemindersSummaryWidgetProvider::class.java to { ids: IntArray ->
                RemindersSummaryWidgetProvider.updateWidgets(context, manager, ids)
            }
        )
        for ((cls, updater) in providers) {
            val ids = manager.getAppWidgetIds(ComponentName(context, cls))
            if (ids.isNotEmpty()) {
                updater(ids)
            }
        }
    }

    fun actionPendingIntent(
        context: Context,
        action: String,
        requestCode: Int
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(EXTRA_WIDGET_ACTION, action)
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getActivity(context, requestCode, intent, flags)
    }

    fun requestPin(context: Context, kind: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return false
        }
        val manager = AppWidgetManager.getInstance(context)
        if (!manager.isRequestPinAppWidgetSupported) {
            return false
        }
        val cls = when (kind) {
            "next" -> NextAppointmentWidgetProvider::class.java
            "today" -> TodayAgendaWidgetProvider::class.java
            "summary" -> RemindersSummaryWidgetProvider::class.java
            else -> return false
        }
        return manager.requestPinAppWidget(ComponentName(context, cls), null, null)
    }
}
