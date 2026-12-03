package com.hagio.parking_saver

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * 2x1 홈 화면 위젯 (차량별)
 *  1줄(작게): 차량 번호(길면 잘림) · 저장 날짜/시간(항상 전부 표시)
 *  2줄(크게): 층 · 구역
 *  터치: 그 차량의 주차 위치 저장 화면 열기
 *  위젯마다 추가할 때 고른 차량을 표시 (ParkingWidgetConfigActivity)
 */
class ParkingWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            updateWidget(context, appWidgetManager, widgetId, widgetData)
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        WidgetCarConfig.remove(context, appWidgetIds)
    }

    companion object {
        fun updateWidget(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int,
            widgetData: SharedPreferences
        ) {
            val cars = WidgetCar.loadAll(widgetData)
            val assignedId = WidgetCarConfig.get(context, widgetId)
            val defaultId = widgetData.getString("widget_default_car", null)

            // 고른 차량 → (없으면) 최근 주차 차량 → (없으면) 첫 번째 차량
            val car = cars.firstOrNull { it.id == assignedId }
                ?: cars.firstOrNull { it.id == defaultId }
                ?: cars.firstOrNull()

            val views = RemoteViews(context.packageName, R.layout.parking_widget).apply {
                if (car == null) {
                    setTextViewText(R.id.widget_number, "parkingSaver")
                    setViewVisibility(R.id.widget_time, View.GONE)
                    setTextViewText(R.id.widget_location, "차량을 추가하세요")
                } else {
                    setTextViewText(R.id.widget_number, car.number)
                    if (car.time.isEmpty()) {
                        setViewVisibility(R.id.widget_time, View.GONE)
                    } else {
                        setViewVisibility(R.id.widget_time, View.VISIBLE)
                        setTextViewText(R.id.widget_time, " · ${car.time}")
                    }
                    setTextViewText(R.id.widget_location, car.location)
                }

                val pendingIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("parkingsaver://park?carId=${car?.id ?: ""}")
                )
                setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            }
            manager.updateAppWidget(widgetId, views)
        }
    }
}
