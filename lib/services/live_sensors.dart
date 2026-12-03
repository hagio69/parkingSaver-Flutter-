import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'location_service.dart';

/// 주차장 진입 전(지상)의 기압 기준
class GroundReference {
  final double pressure; // hPa
  final DateTime time;
  const GroundReference(this.pressure, this.time);
}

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

  // 지상 기준: GPS가 잘 잡히는 바깥(=1층 높이)의 기압을 계속 기억해 두었다가,
  // 지하·실내로 들어가 GPS가 약해지면 그 값과 비교해 층을 계산한다.
  static const groundMaxAge = Duration(minutes: 30); // 이보다 오래되면 날씨 변화로 부정확
  static const _goodAccuracy = 15.0; // m, 이보다 정확할 때만 '바깥'으로 판단
  static const _drivingSpeed = 4.0; // m/s(≈14km/h), 주행 중이면 기준을 계속 갱신
  GroundReference? _ground;

  /// 30분 이내의 지상 기준 (없으면 null)
  GroundReference? get ground {
    final g = _ground;
    if (g == null) return null;
    return DateTime.now().difference(g.time) <= groundMaxAge ? g : null;
  }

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
        _updateGround();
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

  /// 바깥에서 GPS가 정확하게 잡히는 동안 지상 기준 기압을 갱신
  /// - 주행 중(속도 ≥ 14km/h)이면 계속 갱신 → 주차장 입구 직전 값이 남음
  /// - 기준이 없거나 30분이 지났으면 걷는 중이어도 한 번 갱신
  /// - 주차장 안의 경사로는 천천히 달리므로 기준이 바뀌지 않음
  void _updateGround() {
    final p = position;
    final pr = pressure;
    final t = lastUpdate;
    if (p == null || pr == null || t == null) return;
    if (DateTime.now().difference(t) > const Duration(seconds: 5)) return;
    if (p.accuracy > _goodAccuracy) return;
    final g = _ground;
    final stale =
        g == null || DateTime.now().difference(g.time) > groundMaxAge;
    if (p.speed >= _drivingSpeed || stale) {
      _ground = GroundReference(pr, DateTime.now());
    }
  }

  // ───────── 기압 ─────────

  void _startBarometer() {
    if (_baroSub != null || baroUnavailable) return;
    try {
      _baroSub = barometerEventStream().listen(
        (e) {
          _pressureBuf.add(e.pressure);
          if (_pressureBuf.length > 20) _pressureBuf.removeAt(0);
          _updateGround();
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
