import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../models/car.dart';
import '../services/car_store.dart';
import '../services/floor_recommender.dart';
import '../services/location_service.dart';
import '../theme.dart';
import '../utils/floor_utils.dart';
import '../utils/format.dart';

/// ④ 주차 정보 입력 화면
class ParkingInputScreen extends StatefulWidget {
  const ParkingInputScreen({super.key, required this.store, required this.car});
  final CarStore store;
  final Car car;

  @override
  State<ParkingInputScreen> createState() => _ParkingInputScreenState();
}

class _ParkingInputScreenState extends State<ParkingInputScreen> {
  // GPS
  Position? _position;
  String? _gpsMessage;
  bool _gpsLoading = true;

  // 기압 (최근 20개 평균으로 흔들림 완화)
  final List<double> _pressureBuf = [];
  bool _baroUnavailable = false;
  StreamSubscription<BarometerEvent>? _baroSub;
  Timer? _baroTimer;

  // 층 추천
  FloorRecommendation? _rec;
  bool _recComputed = false;

  // 입력
  String? _selectedFloor;
  final _manualCtrl = TextEditingController();
  final _zoneCtrl = TextEditingController();
  bool _saving = false;

  double? get _pressure => _pressureBuf.isEmpty
      ? null
      : _pressureBuf.reduce((a, b) => a + b) / _pressureBuf.length;

  double? get _altitude {
    final a = _position?.altitude;
    return (a == null || a == 0) ? null : a; // 0 = 고도 정보 없음
  }

  @override
  void initState() {
    super.initState();
    _startBarometer();
    _loadGps();
  }

  @override
  void dispose() {
    _baroSub?.cancel();
    _baroTimer?.cancel();
    _manualCtrl.dispose();
    _zoneCtrl.dispose();
    super.dispose();
  }

  // ───────── 센서 ─────────

  void _startBarometer() {
    try {
      _baroSub = barometerEventStream().listen(
        (e) {
          if (!mounted) return;
          setState(() {
            _pressureBuf.add(e.pressure);
            if (_pressureBuf.length > 20) _pressureBuf.removeAt(0);
          });
          if (!_recComputed && _pressureBuf.length >= 5) _computeRecommendation();
        },
        onError: (Object _) {
          if (!mounted) return;
          setState(() => _baroUnavailable = true);
          _computeRecommendation();
        },
        cancelOnError: true,
      );
    } catch (_) {
      _baroUnavailable = true;
    }
    // 4초 동안 값이 없으면 기압계 없는 기기로 판단
    _baroTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted) return;
      if (_pressureBuf.isEmpty) setState(() => _baroUnavailable = true);
      _computeRecommendation();
    });
  }

  Future<void> _loadGps() async {
    setState(() {
      _gpsLoading = true;
      _gpsMessage = null;
      _recComputed = false;
    });
    final r = await LocationService.getCurrent();
    if (!mounted) return;
    setState(() {
      _position = r.position ?? _position;
      _gpsMessage = r.message;
      _gpsLoading = false;
    });
    _computeRecommendation();
  }

  void _computeRecommendation() {
    final pos = _position;
    if (pos == null) return;
    // 기압계가 있는데 아직 값이 충분하지 않으면 기다림
    if (!_baroUnavailable && _pressureBuf.length < 5) return;
    final rec = FloorRecommender.recommend(
      latitude: pos.latitude,
      longitude: pos.longitude,
      altitude: _altitude,
      pressure: _pressure,
      samples: widget.store.samples,
    );
    if (!mounted) return;
    setState(() {
      _rec = rec;
      _recComputed = true;
    });
  }

  // ───────── 입력 ─────────

  void _selectFloor(String floor) {
    setState(() {
      _selectedFloor = _selectedFloor == floor ? null : floor;
      _manualCtrl.clear();
    });
  }

  void _applyRecommendation() {
    final f = _rec?.floor;
    if (f == null) return;
    if (FloorUtils.isPreset(f)) {
      setState(() {
        _selectedFloor = f;
        _manualCtrl.clear();
      });
    } else {
      setState(() {
        _selectedFloor = null;
        _manualCtrl.text = f;
      });
    }
  }

  Future<void> _save() async {
    final floor = _selectedFloor ?? FloorUtils.normalize(_manualCtrl.text);
    if (floor.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('층을 선택하거나 직접 입력해 주세요'),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }
    setState(() => _saving = true);
    final pos = _position;
    await widget.store.saveParking(
      widget.car.id,
      ParkingInfo(
        floor: floor,
        zone: _zoneCtrl.text.trim(),
        latitude: pos?.latitude,
        longitude: pos?.longitude,
        altitude: _altitude,
        pressure: _pressure,
        savedAt: DateTime.now(),
      ),
    );
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  // ───────── UI ─────────

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(context);
    final prev = widget.car.parking;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('주차 위치 저장',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              Text('${widget.car.type} · ${widget.car.number}',
                  style: TextStyle(fontSize: 12.5, color: muted)),
            ],
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (prev != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                    '이전 기록: ${prev.floorAndZone} (${formatShort(prev.savedAt)})',
                    style: TextStyle(fontSize: 12.5, color: muted)),
              ),

            // 현재 위치 센서 정보
            _SectionCard(
              title: '현재 위치',
              trailing: IconButton(
                tooltip: '다시 측정',
                onPressed: _gpsLoading ? null : _loadGps,
                icon: _gpsLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.refresh_rounded),
              ),
              child: Column(
                children: [
                  _SensorRow(
                    icon: Icons.my_location_rounded,
                    label: 'GPS',
                    value: _position != null
                        ? formatCoord(_position!.latitude, _position!.longitude)
                        : (_gpsLoading ? '측정 중…' : (_gpsMessage ?? '-')),
                    sub: _position != null
                        ? '정확도 ±${_position!.accuracy.toStringAsFixed(0)}m'
                            '${_gpsMessage != null ? ' · $_gpsMessage' : ''}'
                        : null,
                  ),
                  _SensorRow(
                    icon: Icons.terrain_outlined,
                    label: '고도',
                    value: _altitude != null
                        ? '${_altitude!.toStringAsFixed(1)} m'
                        : (_gpsLoading ? '측정 중…' : '정보 없음'),
                  ),
                  _SensorRow(
                    icon: Icons.speed_rounded,
                    label: '기압',
                    value: _pressure != null
                        ? '${_pressure!.toStringAsFixed(2)} hPa'
                        : (_baroUnavailable ? '기압 센서 없음' : '측정 중…'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 추천 층
            if (_rec != null) ...[
              _RecommendBanner(rec: _rec!, onApply: _applyRecommendation),
              const SizedBox(height: 12),
            ],

            // 층 선택
            _SectionCard(
              title: '층',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FloorRow(
                    floors: FloorUtils.aboveGround,
                    selected: _selectedFloor,
                    recommended: _rec?.floor,
                    onTap: _selectFloor,
                  ),
                  const SizedBox(height: 8),
                  _FloorRow(
                    floors: FloorUtils.underground,
                    selected: _selectedFloor,
                    recommended: _rec?.floor,
                    onTap: _selectFloor,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _manualCtrl,
                    onChanged: (v) {
                      if (v.trim().isNotEmpty && _selectedFloor != null) {
                        setState(() => _selectedFloor = null);
                      }
                    },
                    decoration: fieldDecoration(context,
                        hint: '그 외의 층 직접 입력 (예: 7층, B6, M층)',
                        icon: Icons.edit_outlined),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 구역
            _SectionCard(
              title: '구역',
              child: TextField(
                controller: _zoneCtrl,
                textInputAction: TextInputAction.done,
                decoration: fieldDecoration(context,
                    hint: '예: A-15, 기둥 C3', icon: Icons.grid_view_rounded),
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: SizedBox(
            height: 56,
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.selected,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              icon: const Icon(Icons.check_rounded),
              label: const Text('저장',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────── 하위 위젯 ─────────

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 36,
            child: Row(
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
                const Spacer(),
                if (trailing != null) trailing!,
              ],
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _SensorRow extends StatelessWidget {
  const _SensorRow(
      {required this.icon, required this.label, required this.value, this.sub});
  final IconData icon;
  final String label;
  final String value;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.selected),
          const SizedBox(width: 10),
          SizedBox(
              width: 36,
              child: Text(label, style: TextStyle(fontSize: 13, color: muted))),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600)),
                if (sub != null)
                  Text(sub!, style: TextStyle(fontSize: 11.5, color: muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecommendBanner extends StatelessWidget {
  const _RecommendBanner({required this.rec, required this.onApply});
  final FloorRecommendation rec;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final fg = AppColors.recommendFg(context);
    return Material(
      color: AppColors.recommendBg(context),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onApply,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: fg, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('예상 층 ${rec.floor}',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: fg)),
                    const SizedBox(height: 2),
                    Text(rec.basis,
                        style: TextStyle(fontSize: 12, color: fg)),
                  ],
                ),
              ),
              TextButton(
                onPressed: onApply,
                style: TextButton.styleFrom(foregroundColor: fg),
                child: const Text('적용'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloorRow extends StatelessWidget {
  const _FloorRow({
    required this.floors,
    required this.selected,
    required this.recommended,
    required this.onTap,
  });
  final List<String> floors;
  final String? selected;
  final String? recommended;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < floors.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _FloorButton(
              label: floors[i],
              isSelected: selected == floors[i],
              isRecommended: selected != floors[i] && recommended == floors[i],
              onTap: () => onTap(floors[i]),
            ),
          ),
        ],
      ],
    );
  }
}

/// 층 버튼: 선택 = 블루 / 추천 = 회색 / 기본 = 테두리만
class _FloorButton extends StatelessWidget {
  const _FloorButton({
    required this.label,
    required this.isSelected,
    required this.isRecommended,
    required this.onTap,
  });
  final String label;
  final bool isSelected;
  final bool isRecommended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    final Color border;
    if (isSelected) {
      bg = AppColors.selected;
      fg = AppColors.onSelected;
      border = AppColors.selected;
    } else if (isRecommended) {
      bg = AppColors.recommendBg(context);
      fg = AppColors.recommendFg(context);
      border = AppColors.recommendFg(context);
    } else {
      bg = AppColors.card(context);
      fg = Theme.of(context).colorScheme.onSurface;
      border = AppColors.border(context);
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: 48,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: isRecommended ? 1.5 : 1),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700, color: fg)),
              if (isRecommended)
                Positioned(
                  top: 3,
                  child: Text('추천',
                      style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w600,
                          color: fg)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
