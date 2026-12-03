import 'package:flutter/foundation.dart';

import '../models/car.dart';
import '../utils/floor_utils.dart';
import 'storage_service.dart';
import 'widget_service.dart';

/// 앱 전체 상태 (차량 목록 + 층 추천용 기록)
class CarStore extends ChangeNotifier {
  static const _maxSamples = 300;

  final _storage = StorageService();
  List<Car> _cars = [];
  List<FloorSample> _samples = [];

  List<Car> get cars => List.unmodifiable(_cars);
  List<FloorSample> get samples => List.unmodifiable(_samples);

  Future<void> load() async {
    _cars = await _storage.loadCars();
    _samples = await _storage.loadSamples();
    notifyListeners();
    await WidgetService.update(_cars);
  }

  Car? findById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final c in _cars) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> addCar(String type, String number) async {
    _cars.add(Car(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      type: type,
      number: number,
    ));
    await _commit();
  }

  Future<void> updateCar(String id,
      {required String type, required String number}) async {
    _replace(id, (c) => c.copyWith(type: type, number: number));
    await _commit();
  }

  Future<void> deleteCar(String id) async {
    _cars.removeWhere((c) => c.id == id);
    await _commit();
  }

  Future<void> clearParking(String id) async {
    _replace(id, (c) => c.copyWith(clearParking: true));
    await _commit();
  }

  Future<void> saveParking(String id, ParkingInfo info) async {
    _replace(id, (c) => c.copyWith(parking: info));

    // 층 추천용 기록 추가 (숫자로 해석 가능한 층 + GPS가 있을 때만)
    final level = FloorUtils.toLevel(info.floor);
    if (level != null && info.hasGps) {
      _samples.add(FloorSample(
        latitude: info.latitude!,
        longitude: info.longitude!,
        altitude: info.altitude,
        pressure: info.pressure,
        level: level,
        savedAt: info.savedAt,
      ));
      if (_samples.length > _maxSamples) {
        _samples.removeRange(0, _samples.length - _maxSamples);
      }
      await _storage.saveSamples(_samples);
    }
    await _commit();
  }

  void _replace(String id, Car Function(Car) update) {
    final i = _cars.indexWhere((c) => c.id == id);
    if (i >= 0) _cars[i] = update(_cars[i]);
  }

  Future<void> _commit() async {
    notifyListeners();
    await _storage.saveCars(_cars);
    await WidgetService.update(_cars);
  }
}
