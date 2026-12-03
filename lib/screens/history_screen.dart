import 'package:flutter/material.dart';

import '../models/car.dart';
import '../services/car_store.dart';
import '../theme.dart';
import '../utils/format.dart';

/// 차량별 주차 기록 조회
/// - 날짜별로 묶어 최신 순으로 표시
/// - 왼쪽으로 밀어서 1건 삭제 (실행 취소 가능), 오른쪽 위 버튼으로 전체 삭제
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.store, required this.carId});
  final CarStore store;
  final String carId;

  Future<void> _clearAll(BuildContext context, Car car, int count) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('기록 전체 삭제'),
        content: Text('${car.number}의 주차 기록 $count건을 모두 지울까요?\n'
            '현재 주차 정보는 그대로 남아요.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('취소')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
                foregroundColor: AppColors.danger(context)),
            child: const Text('모두 삭제'),
          ),
        ],
      ),
    );
    if (ok == true) await store.clearHistory(car.id);
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(context);

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final car = store.findById(carId);
        final entries = car == null ? <HistoryEntry>[] : store.historyFor(carId);

        // 날짜 머리글 + 기록을 하나의 목록으로
        final items = <Object>[];
        DateTime? prevDay;
        for (final e in entries) {
          final t = e.parking.savedAt;
          if (prevDay == null || !isSameDay(prevDay, t)) {
            items.add(t);
            prevDay = t;
          }
          items.add(e);
        }

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('주차 기록',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                if (car != null)
                  Text('${car.type} · ${car.number} · ${entries.length}건',
                      style: TextStyle(fontSize: 12.5, color: muted)),
              ],
            ),
            actions: [
              if (car != null && entries.isNotEmpty)
                IconButton(
                  tooltip: '기록 전체 삭제',
                  icon: const Icon(Icons.delete_sweep_outlined),
                  onPressed: () => _clearAll(context, car, entries.length),
                ),
            ],
          ),
          body: entries.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.history_rounded, size: 40, color: muted),
                      const SizedBox(height: 8),
                      Text('저장된 주차 기록이 없어요',
                          style: TextStyle(color: muted)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final item = items[i];
                    if (item is DateTime) {
                      return Padding(
                        padding: EdgeInsets.fromLTRB(4, i == 0 ? 4 : 18, 0, 8),
                        child: Text(formatDate(item),
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: muted)),
                      );
                    }
                    final e = item as HistoryEntry;
                    final isCurrent = car?.parking != null &&
                        car!.parking!.savedAt == e.parking.savedAt;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Dismissible(
                        key: ValueKey(e.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          decoration: BoxDecoration(
                            color: AppColors.danger(context),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(Icons.delete_outline_rounded,
                              color: Colors.white),
                        ),
                        onDismissed: (_) {
                          store.deleteHistory(e.id);
                          final messenger = ScaffoldMessenger.of(context);
                          messenger.hideCurrentSnackBar();
                          messenger.showSnackBar(SnackBar(
                            content: Text(
                                '${formatShort(e.parking.savedAt)} 기록을 삭제했어요'),
                            behavior: SnackBarBehavior.floating,
                            action: SnackBarAction(
                              label: '실행 취소',
                              onPressed: () => store.restoreHistory(e),
                            ),
                          ));
                        },
                        child: _HistoryTile(entry: e, isCurrent: isCurrent),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.entry, required this.isCurrent});
  final HistoryEntry entry;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(context);
    final p = entry.parking;

    final details = <String>[
      if (p.hasGps) formatCoord(p.latitude!, p.longitude!),
      if (p.altitude != null) '고도 ${p.altitude!.toStringAsFixed(1)}m',
      if (p.pressure != null) '기압 ${p.pressure!.toStringAsFixed(1)}hPa',
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: isCurrent
            ? Border.all(color: AppColors.selected, width: 1.5)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(p.floor,
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.selected,
                      height: 1)),
              if (p.zone.isNotEmpty) ...[
                const SizedBox(width: 10),
                Flexible(
                  child: Text(p.zone,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w700, height: 1)),
                ),
              ],
              const Spacer(),
              if (isCurrent)
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.selected,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text('현재',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                ),
              Text(formatTime(p.savedAt),
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600, color: muted)),
            ],
          ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(details.join('  ·  '),
                style: TextStyle(fontSize: 12, color: muted, height: 1.4)),
          ],
        ],
      ),
    );
  }
}
