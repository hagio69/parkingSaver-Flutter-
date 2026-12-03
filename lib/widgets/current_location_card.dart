import 'package:flutter/material.dart';

import '../services/live_sensors.dart';
import '../theme.dart';
import '../utils/format.dart';

/// '현재 위치' 카드: GPS 좌표 · 고도 · 기압을 실시간으로 표시
/// 홈 화면과 주차 위치 저장 화면에서 함께 사용 (LiveSensors 공유)
class CurrentLocationCard extends StatelessWidget {
  const CurrentLocationCard({super.key, this.title = '현재 위치'});
  final String title;

  static String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final s = LiveSensors.instance;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final muted = AppColors.textMuted(context);
        final pos = s.position;

        // 상태: 실시간(초록) / 신호 약함(주황) / 연결 중(회색)
        final Color statusColor;
        final String statusText;
        if (s.isLive) {
          statusColor = const Color(0xFF22C55E);
          statusText = '실시간';
        } else if (pos != null) {
          statusColor = const Color(0xFFF59E0B);
          final t = s.lastUpdate;
          statusText = t == null
              ? '신호 기다리는 중'
              : '신호 약함 · ${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}';
        } else {
          statusColor = AppColors.border(context);
          statusText = s.gpsMessage == null ? '연결 중' : '위치 없음';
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
                  Text(title,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 10),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                        color: statusColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(statusText,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: muted)),
                  ),
                  IconButton(
                    tooltip: 'GPS 다시 연결',
                    visualDensity: VisualDensity.compact,
                    onPressed: s.gpsStarting ? null : s.restartGps,
                    icon: s.gpsStarting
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
                    : (s.gpsMessage ?? '측정 중…'),
                sub: pos != null
                    ? '정확도 ±${pos.accuracy.toStringAsFixed(0)}m'
                        '${s.gpsMessage != null ? ' · ${s.gpsMessage}' : ''}'
                    : null,
              ),
              Row(
                children: [
                  Expanded(
                    child: _row(
                      context,
                      Icons.terrain_outlined,
                      '고도',
                      s.altitude != null
                          ? '${s.altitude!.toStringAsFixed(1)} m'
                          : (pos == null ? '측정 중…' : '정보 없음'),
                    ),
                  ),
                  Expanded(
                    child: _row(
                      context,
                      Icons.speed_rounded,
                      '기압',
                      s.pressure != null
                          ? '${s.pressure!.toStringAsFixed(1)} hPa'
                          : (s.baroUnavailable ? '센서 없음' : '측정 중…'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  static Widget _row(
      BuildContext context, IconData icon, String label, String value,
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
