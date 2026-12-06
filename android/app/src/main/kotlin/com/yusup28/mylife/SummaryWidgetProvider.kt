package com.yusup28.mylife

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/// Widget ringkasan keuangan 4x2: saldo total + pemasukan/pengeluaran
/// bulan berjalan. Data dikirim dari Dart via home_widget (SharedPreferences
/// "HomeWidgetPreferences") setiap kali FinanceProvider memuat ulang data.
///
/// Tap di mana pun membuka aplikasi (v1); quick-add tanpa buka app menyusul.
class SummaryWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(appWidgetId, buildViews(context))
        }
    }

    private fun buildViews(context: Context): RemoteViews {
        val prefs = context.getSharedPreferences(
            "HomeWidgetPreferences",
            Context.MODE_PRIVATE,
        )
        val views = RemoteViews(context.packageName, R.layout.summary_widget)
        views.setTextViewText(
            R.id.widget_month,
            prefs.getString("widget_month", "Mylife"),
        )
        views.setTextViewText(
            R.id.widget_balance,
            prefs.getString("widget_balance", "Rp 0"),
        )
        views.setTextViewText(
            R.id.widget_income,
            prefs.getString("widget_income", "+ Rp 0"),
        )
        views.setTextViewText(
            R.id.widget_expense,
            prefs.getString("widget_expense", "- Rp 0"),
        )
        val openApp = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        views.setOnClickPendingIntent(R.id.widget_root, openApp)
        return views
    }
}
