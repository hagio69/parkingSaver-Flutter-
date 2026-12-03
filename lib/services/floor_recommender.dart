import 'dart:math';

import '../models/car.dart';
import '../utils/floor_utils.dart';
import 'live_sensors.dart';
import 'location_service.dart';

class FloorRecommendation {
  final String floor; // 추천 층 이름
  final String basis; // 근거 설명

  const FloorRecommendation({required this.floor, required this.basis});
}

/// 이전에 저장한 기록 중 현재 위치와 가까운(같은 주차장) 것을 기준으로
/// 기압(또는 GPS 고도) 차이 → 층 차이로 환산해 예상 층을 추천한다.
class FloorRecommender {
  static const double nearbyRadius = 80; // m, 같은 주차장으로 보는 반경
  static const double floorHeight = 3.0; // m, 주차장 한 층 높이(대략)
  static const Duration pressureFreshness = Duration(hours: 3);
  // 기압은 날씨에 따라 시간당 최대 1hPa(≈8m) 정도 변해서, 오래된 기록과의
  // 기압 비교는 신뢰도가 떨어진다. 그래서 3시간 이내 기록만 기압으로 비교한다.

  static FloorRecommendation? recommend({
    required double latitude,
    required double longitude,
    double? altitude,
    double? pressure,
    GroundReference? ground,
    required List<FloorSample> samples,
    DateTime? now,
  }) {
    now ??= DateTime.now();
    final nearby = samples
        .where((s) =>
            LocationService.distance(
                latitude, longitude, s.latitude, s.longitude) <=
            nearbyRadius)
        .toList()
      ..sort((a, b) => b.savedAt.compareTo(a.savedAt)); // 최신 순

    // 1) 이 주차장의 최근(3시간 이내) 기록과 기압 비교 — 가장 정확
    if (pressure != null) {
      for (final s in nearby) {
        if (s.pressure == null) continue;
        if (now.difference(s.savedAt).abs() > pressureFreshness) continue;
        final dh = baroAltitude(pressure) - baroAltitude(s.pressure!);
        return _fromDelta(s, dh, '기압 기준');
      }
    }

    // 2) 진입 기준: 주차장에 들어오기 전 지상(1층)의 기압과 비교
    //    처음 가는 곳에서도 동작 (앱이 켜져 있는 상태로 진입했을 때)
    if (pressure != null && ground != null) {
      final dh = baroAltitude(pressure) - baroAltitude(ground.pressure);
      final steps = (dh / floorHeight).round();
      final level = FloorUtils.shift(1, steps);
      final diff = dh.abs() < 0.5
          ? '지상과 같은 높이'
          : '지상보다 ${dh > 0 ? '+' : '−'}${dh.abs().toStringAsFixed(1)}m';
      return FloorRecommendation(
          floor: FloorUtils.fromLevel(level), basis: '진입 기준 · $diff');
    }

    if (nearby.isEmpty) return null;

    // 3) GPS 고도 비교 — 오차가 크지만 날씨 영향이 없음
    if (altitude != null) {
      for (final s in nearby) {
        if (s.altitude == null) continue;
        final dh = altitude - s.altitude!;
        return _fromDelta(s, dh, 'GPS 고도 기준');
      }
    }

    // 4) 이 주차장에서 가장 자주 세운 층
    final counts = <int, int>{};
    for (final s in nearby) {
      counts[s.level] = (counts[s.level] ?? 0) + 1;
    }
    final best =
        counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    return FloorRecommendation(
        floor: FloorUtils.fromLevel(best), basis: '이 주차장에서 자주 세운 층');
  }

  static FloorRecommendation _fromDelta(FloorSample ref, double dh, String basis) {
    final steps = (dh / floorHeight).round();
    final level = FloorUtils.shift(ref.level, steps);
    final refName = FloorUtils.fromLevel(ref.level);
    final diff = dh.abs() < 0.5
        ? '같은 높이'
        : '${dh > 0 ? '+' : ''}${dh.toStringAsFixed(1)}m';
    return FloorRecommendation(
      floor: FloorUtils.fromLevel(level),
      basis: '$basis · 이전 기록 $refName 대비 $diff',
    );
  }

  /// 국제표준대기 공식: 기압(hPa) → 기압 고도(m)
  static double baroAltitude(double hPa) =>
      44330.0 * (1 - pow(hPa / 1013.25, 1 / 5.255).toDouble());
}
