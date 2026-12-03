package com.hagio.parking_saver

import android.app.Activity
import android.app.AlertDialog
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.content.res.Configuration
import android.os.Bundle
import android.widget.Toast

/**
 * 위젯을 홈 화면에 추가할 때(또는 Android 12+에서 위젯 길게 눌러 '설정') 뜨는 차량 선택 창.
 */
class ParkingWidgetConfigActivity : Activity() {

    private var widgetId = AppWidgetManager.INVALID_APPWIDGET_ID

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // 사용자가 그냥 닫으면 위젯 추가 취소
        setResult(RESULT_CANCELED)

        widgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        val cars = WidgetCar.loadAll(WidgetCar.widgetData(this))
        when {
            cars.isEmpty() -> {
                // 차량이 없어도 위젯은 추가. 앱에서 차량을 등록하면 자동으로 표시됨
                Toast.makeText(this, "앱에서 차량을 먼저 등록해 주세요", Toast.LENGTH_LONG).show()
                finishWith(null)
            }
            cars.size == 1 -> finishWith(cars[0].id)
            else -> showPicker(cars)
        }
    }

    private fun showPicker(cars: List<WidgetCar>) {
        val labels = cars.map {
            if (it.time.isEmpty()) "${it.number}   (주차 정보 없음)"
            else "${it.number}   ${it.location}"
        }.toTypedArray()

        AlertDialog.Builder(this, dialogTheme())
            .setTitle("위젯에 표시할 차량")
            .setItems(labels) { _, which -> finishWith(cars[which].id) }
            .setOnCancelListener { finish() }
            .show()
    }

    private fun finishWith(carId: String?) {
        if (carId != null) WidgetCarConfig.set(this, widgetId, carId)
        ParkingWidgetProvider.updateWidget(
            this,
            AppWidgetManager.getInstance(this),
            widgetId,
            WidgetCar.widgetData(this)
        )
        setResult(
            RESULT_OK,
            Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
        )
        finish()
    }

    private fun dialogTheme(): Int {
        val night = (resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
            Configuration.UI_MODE_NIGHT_YES
        return if (night) android.R.style.Theme_DeviceDefault_Dialog_Alert
        else android.R.style.Theme_DeviceDefault_Light_Dialog_Alert
    }
}
