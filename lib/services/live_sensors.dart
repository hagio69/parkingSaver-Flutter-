import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'location_service.dart';

/// 앱 전체가 함께 쓰는 실시간 센서 (GPS 좌표·고도 + 기압)
/// - 홈 화면의 '현재 위치' 카드와 주차 위치 저장 화면이 같은 값을 사용
/// - 앱이 백그라운드로 가면 stop(), 돌아오면 start() (main.dart에서 처리)
class LiveSensors extends ChangeNotifier {
  LiveSensors._();
  static final LiveSensors instance = LiveSensors._();

  static const staleAfter = Duration(seconds: 10);

  bool _running = false;

  // GPS
  Position? position;
  DateTime? lastUpdate;
  String? gpsMessage;
  bool gpsStarting = false;
  StreamSubscription<Position>? _posSub;

  // 기압 (최근 20개 평균으로 흔들림 완화)
  final List<double> _pressureBuf = [];
  bool baroUnavailable = false;
  StreamSubscription<BarometerEvent>? _baroSub;
  Timer? _baroTimer;

  // '신호 약함' 판정을 위해 주기적으로 화면 갱신
  Timer? _ticker;

  double? get pressure => _pressureBuf.isEmpty
      ? null
      : _pressureBuf.reduce((a, b) => a + b) / _pressureBuf.length;

  double? get altitude {
    final a = position?.altitude;
    return (a == null || a == 0) ? null : a; // 0 = 고도 정보 없음
  }

  bool get isLive =>
      _posSub != null &&
      lastUpdate != null &&
      DateTime.now().difference(lastUpdate!) < staleAfter;

  void start() {
    if (_running) return;
    _running = true;
    _startBarometer();
    _startGps();
    _ticker ??= Timer.periodic(const Duration(seconds: 2), (_) {
      notifyListeners();
    });
  }

  void stop() {
    _running = false;
    _stopGps();
    _stopBarometer();
    _ticker?.cancel();
    _ticker = null;
  }

  void restartGps() {
    _stopGps();
    _startGps();
  }

  // ───────── GPS ─────────

  Future<void> _startGps() async {
    if (_posSub != null || gpsStarting || !_running) return;
    gpsStarting = true;
    gpsMessage = null;
    notifyListeners();

    final err = await LocationService.ensurePermission();
    if (!_running) {
      gpsStarting = false;
      return;
    }
    if (err != null) {
      gpsMessage = err;
      gpsStarting = false;
      notifyListeners();
      return;
    }

    // 첫 신호를 기다리는 동안 마지막 위치를 먼저 보여 줌
    if (position == null) {
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null && position == null) {
          position = last;
          notifyListeners();
        }
      } catch (_) {}
    }
    if (!_running || _posSub != null) {
      gpsStarting = false;
      return;
    }

    _posSub = LocationService.positionStream().listen(
      (p) {
        position = p;
        lastUpdate = DateTime.now();
        gpsMessage = null;
        notifyListeners();
      },
      onError: (Object _) {
        gpsMessage = '위치를 받을 수 없어요 (GPS를 확인하세요)';
        _posSub?.cancel();
        _posSub = null;
        notifyListeners();
      },
    );
    gpsStarting = false;
    notifyListeners();
  }

  void _stopGps() {
    _posSub?.cancel();
    _posSub = null;
  }

  // ───────── 기압 ─────────

  void _startBarometer() {
    if (_baroSub != null || baroUnavailable) return;
    try {
      _baroSub = barometerEventStream().listen(
        (e) {
          _pressureBuf.add(e.pressure);
          if (_pressureBuf.length > 20) _pressureBuf.removeAt(0);
          notifyListeners();
        },
        onError: (Object _) {
          baroUnavailable = true;
          _baroSub = null;
          notifyListeners();
        },
        cancelOnError: true,
      );
    } catch (_) {
      baroUnavailable = true;
      return;
    }
    // 4초 동안 값이 없으면 기압 센서가 없는 기기로 판단
    _baroTimer?.cancel();
    _baroTimer = Timer(const Duration(seconds: 4), () {
      if (_pressureBuf.isEmpty) {
        baroUnavailable = true;
        notifyListeners();
      }
    });
  }

  void _stopBarometer() {
    _baroSub?.cancel();
    _baroSub = null;
    _baroTimer?.cancel();
  }
}
