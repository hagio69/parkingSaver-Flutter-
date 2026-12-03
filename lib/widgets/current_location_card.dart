import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../services/location_service.dart';
import '../theme.dart';
import '../utils/format.dart';

/// 홈 화면의 '현재 위치' 카드: GPS 좌표 · 고도 · 기압을 실시간으로 표시
/// - GPS: 위치 스트림으로 약 1초마다 갱신
/// - 기압: 센서 값을 계속 받아 최근 20개 평균 표시
/// - 앱이 백그라운드로 가면 둘 다 멈추고, 돌아오면 다시 시작 (배터리 절약)
class CurrentLocationCard extends StatefulWidget {
  const CurrentLocationCard({super.key});

  @override
  State<CurrentLocationCard> createState() => _CurrentLocationCardState();
}

class _CurrentLocationCardState extends State<CurrentLocationCard>
    with WidgetsBindingObserver {
  static const _staleAfter = Duration(seconds: 10);

  // GPS
  Position? _position;
  DateTime? _lastUpdate;
  String? _gpsMessage;
  bool _gpsStarting = false;
  StreamSubscription<Position>? _posSub;

  // 기압
  final List<double> _pressureBuf = [];
  bool _baroUnavailable = false;
  StreamSubscription<BarometerEvent>? _baroSub;
  Timer? _baroTimer;

  // '마지막 갱신' 표시를 주기적으로 다시 그리기 위한 타이머
  Timer? _ticker;

  double? get _pressure => _pressureBuf.isEmpty
      ? null
      : _pressureBuf.reduce((a, b) => a + b) / _pressureBuf.length;

  double? get _altitude {
    final a = _position?.altitude;
    return (a == null || a == 0) ? null : a; // 0 = 고도 정보 없음
  }

  bool get _isLive =>
      _posSub != null &&
      _lastUpdate != null &&
      DateTime.now().difference(_lastUpdate!) < _staleAfter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopAll();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startAll();
    } else if (state == AppLifecycleState.paused) {
      _stopAll();
    }
  }

  void _startAll() {
    _startBarometer();
    _startGps();
    _ticker ??= Timer.periodic(const Duration(seconds: 2), (_) {
      if (mounted) setState(() {});
    });
  }

  void _stopAll() {
    _stopBarometer();
    _stopGps();
    _ticker?.cancel();
    _ticker = null;
  }

  // ───────── GPS (실시간) ─────────

  Future<void> _startGps() async {
    if (_posSub != null || _gpsStarting) return;
    _gpsStarting = true;
    if (mounted) setState(() => _gpsMessage = null);

    final err = await LocationService.ensurePermission();
    if (!mounted) {
      _gpsStarting = false;
      return;
    }
    if (err != null) {
      setState(() {
        _gpsMessage = err;
        _gpsStarting = false;
      });
      return;
    }

    // 첫 신호를 기다리는 동안 마지막 위치를 먼저 보여 줌
    if (_position == null) {
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (mounted && last != null && _position == null) {
          setState(() => _position = last);
        }
      } catch (_) {}
    }
    if (!mounted) {
      _gpsStarting = false;
      return;
    }

    _posSub = LocationService.positionStream().listen(
      (p) {
        if (!mounted) return;
        setState(() {
          _position = p;
          _lastUpdate = DateTime.now();
          _gpsMessage = null;
        });
      },
      onError: (Object _) {
        if (!mounted) return;
        setState(() => _gpsMessage = '위치를 받을 수 없어요 (GPS를 확인하세요)');
        _posSub?.cancel();
        _posSub = null;
      },
    );
    _gpsStarting = false;
    if (mounted) setState(() {});
  }

  void _stopGps() {
    _posSub?.cancel();
    _posSub = null;
  }

  void _restartGps() {
    _stopGps();
    _startGps();
  }

  // ───────── 기압 (실시간) ─────────

  void _startBarometer() {
    if (_baroSub != null || _baroUnavailable) return;
    try {
      _baroSub = barometerEventStream().listen(
        (e) {
          if (!mounted) return;
          setState(() {
            _pressureBuf.add(e.pressure);
            if (_pressureBuf.length > 20) _pressureBuf.removeAt(0);
          });
        },
        onError: (Object _) {
          if (mounted) setState(() => _baroUnavailable = true);
          _baroSub = null;
        },
        cancelOnError: true,
      );
    } catch (_) {
      _baroUnavailable = true;
      return;
    }
    // 4초 동안 값이 없으면 기압 센서가 없는 기기로 판단
    _baroTimer?.cancel();
    _baroTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _pressureBuf.isEmpty) {
        setState(() => _baroUnavailable = true);
      }
    });
  }

  void _stopBarometer() {
    _baroSub?.cancel();
    _baroSub = null;
    _baroTimer?.cancel();
  }

  // ───────── UI ─────────

  String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(context);
    final pos = _position;

    // 상태 표시: 실시간(초록) / 신호 약함(주황) / 연결 중(회색)
    final Color statusColor;
    final String statusText;
    if (_isLive) {
      statusColor = const Color(0xFF22C55E);
      statusText = '실시간';
    } else if (_lastUpdate != null || pos != null) {
      statusColor = const Color(0xFFF59E0B);
      final t = _lastUpdate;
      statusText = t == null
          ? '신호 기다리는 중'
          : '신호 약함 · ${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}';
    } else {
      statusColor = AppColors.border(context);
      statusText = _gpsMessage == null ? '연결 중' : '위치 없음';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('현재 위치',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              Container(
                width: 8,
                height: 8,
                decoration:
                    BoxDecoration(color: statusColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(statusText,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: muted)),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'GPS 다시 연결',
                visualDensity: VisualDensity.compact,
                onPressed: _gpsStarting ? null : _restartGps,
                icon: _gpsStarting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.refresh_rounded, size: 20),
              ),
            ],
          ),
          _row(
            context,
            Icons.my_location_rounded,
            '좌표',
            pos != null
                ? formatCoord(pos.latitude, pos.longitude)
                : (_gpsMessage ?? '측정 중…'),
            sub: pos != null
                ? '정확도 ±${pos.accuracy.toStringAsFixed(0)}m'
                    '${_gpsMessage != null ? ' · $_gpsMessage' : ''}'
                : null,
          ),
          Row(
            children: [
              Expanded(
                child: _row(
                  context,
                  Icons.terrain_outlined,
                  '고도',
                  _altitude != null
                      ? '${_altitude!.toStringAsFixed(1)} m'
                      : (pos == null ? '측정 중…' : '정보 없음'),
                ),
              ),
              Expanded(
                child: _row(
                  context,
                  Icons.speed_rounded,
                  '기압',
                  _pressure != null
                      ? '${_pressure!.toStringAsFixed(1)} hPa'
                      : (_baroUnavailable ? '센서 없음' : '측정 중…'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, IconData icon, String label, String value,
      {String? sub}) {
    final muted = AppColors.textMuted(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.selected),
          const SizedBox(width: 8),
          SizedBox(
              width: 30,
              child:
                  Text(label, style: TextStyle(fontSize: 12.5, color: muted))),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w600)),
                if (sub != null)
                  Text(sub, style: TextStyle(fontSize: 11, color: muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
