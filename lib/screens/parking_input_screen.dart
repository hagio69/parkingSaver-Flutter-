import 'package:flutter/material.dart';

import '../models/car.dart';
import '../services/car_store.dart';
import '../services/floor_recommender.dart';
import '../services/live_sensors.dart';
import '../services/location_service.dart';
import '../theme.dart';
import '../utils/floor_utils.dart';
import '../utils/format.dart';
import '../widgets/current_location_card.dart';

/// ④ 주차 정보 입력 화면
/// 순서: 이전 저장 위치 → 현재 위치(실시간) → 현재 예상 층(실시간) → 층 → 구역
class ParkingInputScreen extends StatefulWidget {
  const ParkingInputScreen({super.key, required this.store, required this.car});
  final CarStore store;
  final Car car;

  @override
  State<ParkingInputScreen> createState() => _ParkingInputScreenState();
}

class _ParkingInputScreenState extends State<ParkingInputScreen> {
  final _sensors = LiveSensors.instance;

  String? _selectedFloor;
  final _manualCtrl = TextEditingController();
  final _zoneCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _sensors.start(); // 이미 실행 중이면 아무 일도 하지 않음
  }

  @override
  void dispose() {
    _manualCtrl.dispose();
    _zoneCtrl.dispose();
    super.dispose();
  }

  /// 현재 센서 값으로 예상 층 계산 (센서 값이 바뀔 때마다 다시 계산)
  FloorRecommendation? _recommend() {
    final p = _sensors.position;
    if (p == null) return null;
    return FloorRecommender.recommend(
      latitude: p.latitude,
      longitude: p.longitude,
      altitude: _sensors.altitude,
      pressure: _sensors.pressure,
      ground: _sensors.ground,
      samples: widget.store.samples,
    );
  }

  void _selectFloor(String floor) {
    setState(() {
      _selectedFloor = _selectedFloor == floor ? null : floor;
      _manualCtrl.clear();
    });
  }

  void _applyFloor(String floor) {
    setState(() {
      if (FloorUtils.isPreset(floor)) {
        _selectedFloor = floor;
        _manualCtrl.clear();
      } else {
        _selectedFloor = null;
        _manualCtrl.text = floor;
      }
    });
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
    final pos = _sensors.position;
    await widget.store.saveParking(
      widget.car.id,
      ParkingInfo(
        floor: floor,
        zone: _zoneCtrl.text.trim(),
        latitude: pos?.latitude,
        longitude: pos?.longitude,
        altitude: _sensors.altitude,
        pressure: _sensors.pressure,
        savedAt: DateTime.now(),
      ),
    );
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(context);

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
        // 센서 값이 바뀔 때마다 예상 층·추천 버튼·이전 위치와의 거리를 다시 그림
        body: ListenableBuilder(
          listenable: _sensors,
          builder: (context, _) {
            final rec = _recommend();
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                // 1) 이전 저장 위치
                _PreviousCard(parking: widget.car.parking, sensors: _sensors),
                const SizedBox(height: 12),

                // 2) 현재 위치 (실시간)
                const CurrentLocationCard(),
                const SizedBox(height: 12),

                // 3) 현재 예상 층 (실시간)
                _EstimateCard(
                  rec: rec,
                  hasPosition: _sensors.position != null,
                  isApplied: rec != null &&
                      (rec.floor == _selectedFloor ||
                          rec.floor == _manualCtrl.text.trim()),
                  onApply: rec == null ? null : () => _applyFloor(rec.floor),
                ),
                const SizedBox(height: 12),

                // 4) 층
                _SectionCard(
                  title: '층',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _FloorRow(
                        floors: FloorUtils.aboveGround,
                        selected: _selectedFloor,
                        recommended: rec?.floor,
                        onTap: _selectFloor,
                      ),
                      const SizedBox(height: 8),
                      _FloorRow(
                        floors: FloorUtils.underground,
                        selected: _selectedFloor,
                        recommended: rec?.floor,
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

                // 5) 구역
                _SectionCard(
                  title: '구역',
                  child: TextField(
                    controller: _zoneCtrl,
                    textInputAction: TextInputAction.done,
                    decoration: fieldDecoration(context,
                        hint: '예: A-15, 기둥 C3',
                        icon: Icons.grid_view_rounded),
                  ),
                ),
              ],
            );
          },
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

// ───────── 1) 이전 저장 위치 ─────────

class _PreviousCard extends StatelessWidget {
  const _PreviousCard({required this.parking, required this.sensors});
  final ParkingInfo? parking;
  final LiveSensors sensors;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(context);
    final p = parking;

    if (p == null) {
      return _SectionCard(
        title: '이전 저장 위치',
        child: Text('저장된 주차 위치가 없어요',
            style: TextStyle(fontSize: 13, color: muted)),
      );
    }

    // 현재 위치와의 거리 (실시간)
    String? distance;
    final cur = sensors.position;
    if (cur != null && p.hasGps) {
      final d = LocationService.distance(
          cur.latitude, cur.longitude, p.latitude!, p.longitude!);
      distance = d < 1000
          ? '현재 위치에서 ${d.toStringAsFixed(0)}m'
          : '현재 위치에서 ${(d / 1000).toStringAsFixed(1)}km';
    }

    return _SectionCard(
      title: '이전 저장 위치',
      trailing: Text(formatFull(p.savedAt),
          style: TextStyle(fontSize: 12, color: muted)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(p.floor,
                  style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: AppColors.selected,
                      height: 1)),
              if (p.zone.isNotEmpty) ...[
                const SizedBox(width: 10),
                Flexible(
                  child: Text(p.zone,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 19, fontWeight: FontWeight.w700, height: 1)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (p.hasGps)
            _info(context, Icons.my_location_rounded,
                formatCoord(p.latitude!, p.longitude!)),
          Wrap(
            spacing: 16,
            children: [
              if (p.altitude != null)
                _info(context, Icons.terrain_outlined,
                    '고도 ${p.altitude!.toStringAsFixed(1)} m'),
              if (p.pressure != null)
                _info(context, Icons.speed_rounded,
                    '기압 ${p.pressure!.toStringAsFixed(1)} hPa'),
            ],
          ),
          if (distance != null)
            _info(context, Icons.near_me_outlined, distance),
        ],
      ),
    );
  }

  Widget _info(BuildContext context, IconData icon, String text) {
    final muted = AppColors.textMuted(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: muted),
          const SizedBox(width: 6),
          Text(text, style: TextStyle(fontSize: 12.5, color: muted)),
        ],
      ),
    );
  }
}

// ───────── 3) 현재 예상 층 ─────────

class _EstimateCard extends StatelessWidget {
  const _EstimateCard({
    required this.rec,
    required this.hasPosition,
    required this.isApplied,
    required this.onApply,
  });
  final FloorRecommendation? rec;
  final bool hasPosition;
  final bool isApplied;
  final VoidCallback? onApply;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(context);
    final r = rec;

    if (r == null) {
      return _SectionCard(
        title: '현재 예상 층',
        child: Text(
          hasPosition
              ? '이 근처(80m)에 저장한 기록과 진입 기준이 없어 예측할 수 없어요.\n'
                  '주차장에 들어가기 전에 앱을 열어 두면 진입 기준으로 층을 계산해요.'
              : '현재 위치를 측정하는 중이에요…',
          style: TextStyle(fontSize: 13, color: muted, height: 1.4),
        ),
      );
    }

    final fg = AppColors.recommendFg(context);
    return _SectionCard(
      title: '현재 예상 층',
      trailing: Text('실시간', style: TextStyle(fontSize: 11.5, color: muted)),
      child: Row(
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 72),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.recommendBg(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: fg, width: 1.5),
            ),
            alignment: Alignment.center,
            child: Text(r.floor,
                style: TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w800, color: fg)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(r.basis,
                style: TextStyle(fontSize: 12.5, color: muted, height: 1.35)),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            onPressed: isApplied ? null : onApply,
            child: Text(isApplied ? '적용됨' : '적용'),
          ),
        ],
      ),
    );
  }
}

// ───────── 공통 ─────────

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
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 28,
            child: Row(
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700)),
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

/// 층 버튼: 선택 = 블루 / 추천(예상 층) = 회색 / 기본 = 테두리만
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
