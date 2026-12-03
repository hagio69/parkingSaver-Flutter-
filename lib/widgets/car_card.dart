import 'package:flutter/material.dart';

import '../models/car.dart';
import '../theme.dart';
import '../utils/format.dart';

/// 등록된 차량 카드: 차량 정보 + 주차 위치 + (수정 / 삭제 / 주차 정보 지우기)
class CarCard extends StatelessWidget {
  const CarCard({
    super.key,
    required this.car,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    required this.onClearParking,
    required this.onHistory,
    required this.historyCount,
  });

  final Car car;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onClearParking;
  final VoidCallback onHistory;
  final int historyCount;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(context);
    final p = car.parking;

    return Material(
      color: AppColors.card(context),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 차량 정보
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.subtle(context),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.directions_car_rounded,
                        color: AppColors.selected),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(car.type,
                            style: TextStyle(fontSize: 12, color: muted)),
                        const SizedBox(height: 2),
                        Text(car.number,
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  // 주차 기록 보기
                  TextButton.icon(
                    onPressed: onHistory,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.selected,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 36),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.history_rounded, size: 18),
                    label: Text('기록 $historyCount',
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 주차 위치
              if (p == null)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  decoration: BoxDecoration(
                    color: AppColors.subtle(context),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.add_location_alt_outlined, color: muted),
                      const SizedBox(height: 6),
                      Text('저장된 주차 정보가 없어요 · 탭하여 저장',
                          style: TextStyle(fontSize: 13, color: muted)),
                    ],
                  ),
                )
              else
                _ParkingDetail(parking: p),

              const SizedBox(height: 4),
              // 버튼
              Row(
                children: [
                  _ActionButton(
                      icon: Icons.edit_outlined, label: '수정', onTap: onEdit),
                  _ActionButton(
                      icon: Icons.delete_outline_rounded,
                      label: '삭제',
                      color: AppColors.danger(context),
                      onTap: onDelete),
                  const Spacer(),
                  _ActionButton(
                      icon: Icons.location_off_outlined,
                      label: '주차 정보 지우기',
                      onTap: p == null ? null : onClearParking),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ParkingDetail extends StatelessWidget {
  const _ParkingDetail({required this.parking});
  final ParkingInfo parking;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(context);
    final p = parking;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.subtle(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(p.floor,
                  style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppColors.selected,
                      height: 1)),
              if (p.zone.isNotEmpty) ...[
                const SizedBox(width: 10),
                Flexible(
                  child: Text(p.zone,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w700, height: 1)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          _line(context, Icons.schedule_rounded, formatFull(p.savedAt)),
          if (p.hasGps)
            _line(context, Icons.my_location_rounded,
                formatCoord(p.latitude!, p.longitude!)),
          Wrap(
            spacing: 16,
            children: [
              if (p.altitude != null)
                _line(context, Icons.terrain_outlined,
                    '고도 ${p.altitude!.toStringAsFixed(1)} m'),
              if (p.pressure != null)
                _line(context, Icons.speed_rounded,
                    '기압 ${p.pressure!.toStringAsFixed(1)} hPa'),
            ],
          ),
          if (!p.hasGps && p.altitude == null && p.pressure == null)
            Text('위치 센서 정보 없음',
                style: TextStyle(fontSize: 12, color: muted)),
        ],
      ),
    );
  }

  Widget _line(BuildContext context, IconData icon, String text) {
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

class _ActionButton extends StatelessWidget {
  const _ActionButton(
      {required this.icon, required this.label, this.onTap, this.color});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = onTap == null
        ? AppColors.border(context)
        : (color ?? AppColors.textMuted(context));
    return TextButton.icon(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: c,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        minimumSize: const Size(0, 40),
        visualDensity: VisualDensity.compact,
      ),
      icon: Icon(icon, size: 18, color: c),
      label: Text(label, style: TextStyle(fontSize: 13, color: c)),
    );
  }
}
