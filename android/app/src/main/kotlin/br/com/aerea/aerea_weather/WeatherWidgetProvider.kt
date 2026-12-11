package br.com.aerea.aerea_weather

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class WeatherWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (widgetId in appWidgetIds) {
            val options = appWidgetManager.getAppWidgetOptions(widgetId)
            updateSingleWidget(context, appWidgetManager, widgetId, options)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        updateSingleWidget(context, appWidgetManager, appWidgetId, newOptions)
    }

    private fun updateSingleWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        widgetId: Int,
        options: Bundle
    ) {
        val prefs = HomeWidgetPlugin.getData(context)

        val city = prefs.getString("wc_city", "Weather Clear") ?: "Weather Clear"
        val temp = prefs.getString("wc_temp", "--°") ?: "--°"
        val feels = prefs.getString("wc_feels", "Sens. --°") ?: "Sens. --°"
        val minmax = prefs.getString("wc_minmax", "Máx --° · Mín --°") ?: "Máx --° · Mín --°"
        val condition = prefs.getString("wc_condition", "Atualizando") ?: "Atualizando"
        val shortAlert = prefs.getString("wc_short_alert", "Abra o app para atualizar") ?: "Abra o app para atualizar"
        val detailAlert = prefs.getString("wc_detail_alert", "Toque para atualizar a previsão.") ?: "Toque para atualizar a previsão."
        val alertLevel = prefs.getString("wc_alert_level", "safe") ?: "safe"
        val rain = prefs.getString("wc_rain", "--%") ?: "--%"
        val humidity = prefs.getString("wc_humidity", "--%") ?: "--%"
        val uv = prefs.getString("wc_uv", "--") ?: "--"
        val sun = prefs.getString("wc_sun", "--:--") ?: "--:--"
        val tomorrow = prefs.getString("wc_tomorrow", "Toque para ver a previsão completa") ?: "Toque para ver a previsão completa"

        val alertColor = when (alertLevel) {
            "severe" -> Color.parseColor("#FF6B78")
            "warning" -> Color.parseColor("#FFA15C")
            "attention" -> Color.parseColor("#F6C744")
            else -> Color.parseColor("#7FD9C5")
        }

        val minWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 150)
        val minHeight = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 70)

        val layoutId = when {
            minWidth >= 220 && minHeight >= 135 -> R.layout.widget_large
            minWidth >= 220 -> R.layout.widget_medium
            else -> R.layout.widget_small
        }

        val views = RemoteViews(context.packageName, layoutId)

        // Common bindings
        views.setTextViewText(R.id.tv_city, city)
        views.setTextViewText(R.id.tv_temp, temp)

        when (layoutId) {
            R.layout.widget_small -> {
                views.setTextViewText(R.id.tv_short_alert, shortAlert)
                views.setTextColor(R.id.tv_short_alert, alertColor)
            }
            R.layout.widget_medium -> {
                views.setTextViewText(R.id.tv_short_alert, shortAlert)
                views.setTextColor(R.id.tv_short_alert, alertColor)
                views.setTextViewText(R.id.tv_minmax, "$condition · $minmax")
                views.setTextViewText(R.id.tv_quick_metrics, "Chuva $rain · Umid. $humidity · UV $uv")
            }
            R.layout.widget_large -> {
                views.setTextViewText(R.id.tv_condition, "$condition · $minmax")
                views.setTextViewText(R.id.tv_feels, feels)
                views.setTextViewText(R.id.tv_detail_alert, detailAlert)
                views.setTextColor(R.id.tv_detail_alert, alertColor)
                views.setTextViewText(R.id.tv_rain, rain)
                views.setTextViewText(R.id.tv_humidity, humidity)
                views.setTextViewText(R.id.tv_uv, uv)
                views.setTextViewText(R.id.tv_sun, sun)
                views.setTextViewText(R.id.tv_tomorrow, tomorrow)
            }
        }

        // Open Weather Clear when tapping anywhere on the widget
        val launchIntent = Intent(context, MainActivity::class.java)
        val pendingIntent = PendingIntent.getActivity(
            context,
            widgetId,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

        appWidgetManager.updateAppWidget(widgetId, views)
    }
}
