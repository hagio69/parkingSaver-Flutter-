package com.hagio.parking_saver

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray

/** Flutter(WidgetService)가 넘겨준 차량 한 대의 위젯 표시 정보 */
data class WidgetCar(
    val id: String,
    val number: String,
    val time: String,     // 저장 날짜/시간 (주차 정보 없으면 "")
    val location: String  // 층 · 구역
) {
    companion object {
        /** home_widget이 데이터를 저장하는 SharedPreferences */
        fun widgetData(context: Context): SharedPreferences =
            context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)

        fun loadAll(prefs: SharedPreferences): List<WidgetCar> {
            val raw = prefs.getString("widget_cars", null) ?: return emptyList()
            return try {
                val arr = JSONArray(raw)
                (0 until arr.length()).map { i ->
                    val o = arr.getJSONObject(i)
                    WidgetCar(
                        id = o.optString("id"),
                        number = o.optString("number"),
                        time = o.optString("time"),
                        location = o.optString("location")
                    )
                }
            } catch (e: Exception) {
                emptyList()
            }
        }
    }
}

/** 위젯 ID ↔ 차량 ID 연결 저장 */
object WidgetCarConfig {
    private const val PREFS = "ParkingWidgetConfig"

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun get(context: Context, widgetId: Int): String? =
        prefs(context).getString("car_$widgetId", null)

    fun set(context: Context, widgetId: Int, carId: String) {
        prefs(context).edit().putString("car_$widgetId", carId).apply()
    }

    fun remove(context: Context, widgetIds: IntArray) {
        val editor = prefs(context).edit()
        widgetIds.forEach { editor.remove("car_$it") }
        editor.apply()
    }
}
