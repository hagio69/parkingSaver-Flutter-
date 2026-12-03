import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../models/car.dart';
import '../utils/format.dart';

/// 홈 화면 위젯(Android 2x1 / iOS)에 표시할 데이터를 전달한다.
///
/// 위젯은 "차량별"로 동작한다.
/// - 모든 차량 정보를 JSON 목록(widget_cars)으로 넘기고,
/// - 각 위젯은 추가할 때 고른 차량을 목록에서 찾아 표시한다.
/// - 차량을 고르지 않았거나 그 차량이 삭제된 위젯은
///   가장 최근에 주차를 저장한 차량(widget_default_car)을 표시한다.
class WidgetService {
  static const appGroupId = 'group.com.hagio.parkingSaver'; // iOS App Group
  static const androidName = 'ParkingWidgetProvider';
  static const iOSName = 'ParkingWidget';

  static const keyCars = 'widget_cars';
  static const keyDefaultCar = 'widget_default_car';

  static Future<void> init() async {
    try {
      await HomeWidget.setAppGroupId(appGroupId);
    } catch (e) {
      debugPrint('HomeWidget init 실패: $e');
    }
  }

  static Future<void> update(List<Car> cars) async {
    try {
      // 가장 최근에 주차를 저장한 차량 (없으면 첫 번째 차량)
      Car? latest;
      for (final c in cars) {
        if (c.parking == null) continue;
        if (latest == null ||
            c.parking!.savedAt.isAfter(latest.parking!.savedAt)) {
          latest = c;
        }
      }
      latest ??= cars.isNotEmpty ? cars.first : null;

      final list = [
        for (final c in cars)
          {
            'id': c.id,
            'number': c.number,
            // 1줄 오른쪽: 저장 일시 (항상 전부 표시)
            'time': c.parking == null ? '' : formatShort(c.parking!.savedAt),
            // 2줄: 층 · 구역
            'location': c.parking?.floorAndZone ?? '탭하여 주차 저장',
          }
      ];

      await HomeWidget.saveWidgetData<String>(keyCars, jsonEncode(list));
      await HomeWidget.saveWidgetData<String>(keyDefaultCar, latest?.id ?? '');
      await HomeWidget.updateWidget(androidName: androidName, iOSName: iOSName);
    } catch (e) {
      debugPrint('위젯 업데이트 실패: $e');
    }
  }
}
