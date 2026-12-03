import 'dart:async';

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';

import 'models/car.dart';
import 'screens/home_screen.dart';
import 'screens/parking_input_screen.dart';
import 'services/car_store.dart';
import 'services/widget_service.dart';
import 'theme.dart';

final carStore = CarStore();
final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await WidgetService.init();
  await carStore.load();
  runApp(const ParkingSaveApp());
}

class ParkingSaveApp extends StatefulWidget {
  const ParkingSaveApp({super.key});

  @override
  State<ParkingSaveApp> createState() => _ParkingSaveAppState();
}

class _ParkingSaveAppState extends State<ParkingSaveApp> {
  StreamSubscription<Uri?>? _widgetSub;

  @override
  void initState() {
    super.initState();
    // 위젯을 눌러 앱이 처음 실행된 경우
    HomeWidget.initiallyLaunchedFromHomeWidget().then(_handleWidgetUri);
    // 앱이 이미 실행 중일 때 위젯을 누른 경우
    _widgetSub = HomeWidget.widgetClicked.listen(_handleWidgetUri);
  }

  @override
  void dispose() {
    _widgetSub?.cancel();
    super.dispose();
  }

  /// parkingsaver://park?carId=xxx → 해당 차량의 주차 정보 입력 화면
  void _handleWidgetUri(Uri? uri) {
    if (uri == null) return;
    final carId = uri.queryParameters['carId'];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final nav = navigatorKey.currentState;
      if (nav == null) return;
      Car? car = carStore.findById(carId);
      if (car == null && carStore.cars.length == 1) car = carStore.cars.first;
      nav.popUntil((route) => route.isFirst);
      if (car == null) return; // 차량이 없으면 홈 화면에 머무름
      nav.push(MaterialPageRoute(
        builder: (_) => ParkingInputScreen(store: carStore, car: car!),
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'parkingSaver',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: HomeScreen(store: carStore),
    );
  }
}
