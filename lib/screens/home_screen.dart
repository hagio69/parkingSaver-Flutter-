import 'package:flutter/material.dart';

import '../models/car.dart';
import '../services/car_store.dart';
import '../theme.dart';
import '../widgets/car_card.dart';
import '../widgets/car_dialog.dart';
import '../widgets/current_location_card.dart';
import 'history_screen.dart';
import 'parking_input_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.store});
  final CarStore store;

  Future<void> _addCar(BuildContext context) async {
    final r = await showCarForm(context);
    if (r != null) await store.addCar(r.type, r.number);
  }

  Future<void> _editCar(BuildContext context, Car car) async {
    final r = await showCarForm(context,
        initialType: car.type, initialNumber: car.number);
    if (r != null) {
      await store.updateCar(car.id, type: r.type, number: r.number);
    }
  }

  Future<void> _deleteCar(BuildContext context, Car car) async {
    final count = store.historyCount(car.id);
    final ok = await _confirm(context,
        title: '차량 삭제',
        message: count == 0
            ? '${car.number} 차량을 삭제할까요?'
            : '${car.number} 차량을 삭제할까요?\n주차 기록 $count건도 함께 삭제돼요.',
        action: '삭제');
    if (ok) await store.deleteCar(car.id);
  }

  Future<void> _clearParking(BuildContext context, Car car) async {
    final ok = await _confirm(context,
        title: '주차 정보 지우기',
        message: '${car.number}의 주차 정보를 지울까요?',
        action: '지우기');
    if (ok) await store.clearParking(car.id);
  }

  Future<void> _openParking(BuildContext context, Car car) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ParkingInputScreen(store: store, car: car),
    ));
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${car.number} 주차 위치를 저장했어요'),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  void _openHistory(BuildContext context, Car car) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => HistoryScreen(store: store, carId: car.id),
    ));
  }

  Future<bool> _confirm(BuildContext context,
      {required String title,
      required String message,
      required String action}) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('취소')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
                foregroundColor: AppColors.danger(context)),
            child: Text(action),
          ),
        ],
      ),
    );
    return r ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textMuted(context);
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final cars = store.cars;
            return CustomScrollView(
              slivers: [
                // ① 제목
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('parkingSaver',
                            style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5)),
                        const SizedBox(height: 4),
                        Text('내 차, 어디 세웠더라?',
                            style: TextStyle(fontSize: 14, color: muted)),
                      ],
                    ),
                  ),
                ),

                // 현재 위치 (좌표 · 고도 · 기압)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: CurrentLocationCard(),
                  ),
                ),

                // ② 차량 추가
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Material(
                      color: AppColors.selected,
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => _addCar(context),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: 18, vertical: 16),
                          child: Row(
                            children: [
                              Icon(Icons.add_circle_outline_rounded,
                                  color: Colors.white),
                              SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('차량 추가',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700)),
                                    SizedBox(height: 2),
                                    Text('차량 종류와 번호를 등록하세요',
                                        style: TextStyle(
                                            color: Color(0xCCFFFFFF),
                                            fontSize: 12.5)),
                                  ],
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded,
                                  color: Colors.white),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // ③ 등록된 차량 목록
                if (cars.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 20, 8),
                      child: Text('등록된 차량 ${cars.length}',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: muted)),
                    ),
                  ),
                if (cars.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Text('등록된 차량이 없어요',
                          style: TextStyle(color: muted)),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                    sliver: SliverList.separated(
                      itemCount: cars.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, i) {
                        final car = cars[i];
                        return CarCard(
                          car: car,
                          onTap: () => _openParking(context, car),
                          onEdit: () => _editCar(context, car),
                          onDelete: () => _deleteCar(context, car),
                          onClearParking: () => _clearParking(context, car),
                          onHistory: () => _openHistory(context, car),
                          historyCount: store.historyCount(car.id),
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
