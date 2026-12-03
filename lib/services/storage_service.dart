import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/car.dart';

class StorageService {
  static const _carsKey = 'cars_v1';
  static const _samplesKey = 'floor_samples_v1';
  static const _historyKey = 'parking_history_v1';

  Future<List<Car>> loadCars() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_carsKey);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => Car.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveCars(List<Car> cars) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _carsKey, jsonEncode(cars.map((c) => c.toJson()).toList()));
  }

  Future<List<FloorSample>> loadSamples() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_samplesKey);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => FloorSample.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveSamples(List<FloorSample> samples) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _samplesKey, jsonEncode(samples.map((s) => s.toJson()).toList()));
  }

  Future<List<HistoryEntry>> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyKey);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => HistoryEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveHistory(List<HistoryEntry> history) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _historyKey, jsonEncode(history.map((h) => h.toJson()).toList()));
  }
}
