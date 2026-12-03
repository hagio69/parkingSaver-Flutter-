import 'package:flutter/foundation.dart';

import '../models/car.dart';
import '../utils/floor_utils.dart';
import 'storage_service.dart';
import 'widget_service.dart';

/// 앱 전체 상태 (차량 목록 + 주차 기록 + 층 추천용 기록)
class CarStore extends ChangeNotifier {
  static const _maxSamples = 300;
  static const _maxHistoryPerCar = 200; // 차량당 주차 기록 최대 개수

  final _storage = StorageService();
  List<Car> _cars = [];
  List<FloorSample> _samples = [];
  List<HistoryEntry> _history = [];

  List<Car> get cars => List.unmodifiable(_cars);
  List<FloorSample> get samples => List.unmodifiable(_samples);

  /// 차량의 주차 기록 (최신 순)
  List<HistoryEntry> historyFor(String carId) =>
      _history.where((h) => h.carId == carId).toList()
        ..sort((a, b) => b.parking.savedAt.compareTo(a.parking.savedAt));

  int historyCount(String carId) =>
      _history.where((h) => h.carId == carId).length;

  Future<void> load() async {
    _cars = await _storage.loadCars();
    _samples = await _storage.loadSamples();
    _history = await _storage.loadHistory();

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
      id: _newId(),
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

  /// 차량 삭제 (그 차량의 주차 기록도 함께 삭제)
  Future<void> deleteCar(String id) async {
    _cars.removeWhere((c) => c.id == id);
    _history.removeWhere((h) => h.carId == id);
    await _storage.saveHistory(_history);
    await _commit();
  }

  Future<void> clearParking(String id) async {
    _replace(id, (c) => c.copyWith(clearParking: true));
    await _commit();
  }

  Future<void> saveParking(String id, ParkingInfo info) async {
    _replace(id, (c) => c.copyWith(parking: info));

    // 주차 기록에 추가 (차량당 최대 개수를 넘으면 가장 오래된 것부터 삭제)
    _history.add(HistoryEntry(id: _newId(), carId: id, parking: info));
    final mine = _history.where((h) => h.carId == id).toList()
      ..sort((a, b) => a.parking.savedAt.compareTo(b.parking.savedAt));
    if (mine.length > _maxHistoryPerCar) {
      final remove = mine.take(mine.length - _maxHistoryPerCar).toSet();
      _history.removeWhere(remove.contains);
    }
    await _storage.saveHistory(_history);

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

  /// 기록 1건 삭제
  Future<void> deleteHistory(String entryId) async {
    _history.removeWhere((h) => h.id == entryId);
    notifyListeners();
    await _storage.saveHistory(_history);
  }

  /// 삭제한 기록 되돌리기
  Future<void> restoreHistory(HistoryEntry entry) async {
    if (_history.any((h) => h.id == entry.id)) return;
    _history.add(entry);
    notifyListeners();
    await _storage.saveHistory(_history);
  }

  /// 차량의 기록 전체 삭제 (현재 주차 정보는 그대로)
  Future<void> clearHistory(String carId) async {
    _history.removeWhere((h) => h.carId == carId);
    notifyListeners();
    await _storage.saveHistory(_history);
  }

  int _seq = 0;
  String _newId() => '${DateTime.now().microsecondsSinceEpoch}_${_seq++}';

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
