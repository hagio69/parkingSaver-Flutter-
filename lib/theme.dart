import 'package:flutter/material.dart';

/// 색상 팔레트
/// - 선택 층: 선명한 블루 (회색 추천과 대비가 가장 분명하고 라이트/다크 모두에서 읽기 쉬움)
/// - 추천 층: 중립 회색 + 점선 테두리 느낌의 옅은 배경
class AppColors {
  static const selected = Color(0xFF2F6BFF);
  static const onSelected = Colors.white;

  static Color background(BuildContext c) =>
      _dark(c) ? const Color(0xFF0F1115) : const Color(0xFFF5F6F8);
  static Color card(BuildContext c) =>
      _dark(c) ? const Color(0xFF1A1D23) : Colors.white;
  static Color subtle(BuildContext c) =>
      _dark(c) ? const Color(0xFF252932) : const Color(0xFFF1F3F6);
  static Color textMuted(BuildContext c) =>
      _dark(c) ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
  static Color border(BuildContext c) =>
      _dark(c) ? const Color(0xFF2E333D) : const Color(0xFFE4E7EC);

  // 추천(회색)
  static Color recommendBg(BuildContext c) =>
      _dark(c) ? const Color(0xFF3A3F48) : const Color(0xFFE5E7EB);
  static Color recommendFg(BuildContext c) =>
      _dark(c) ? const Color(0xFFD1D5DB) : const Color(0xFF4B5563);

  static Color danger(BuildContext c) =>
      _dark(c) ? const Color(0xFFFF8A80) : const Color(0xFFDC2626);

  static bool _dark(BuildContext c) =>
      Theme.of(c).brightness == Brightness.dark;
}

ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.selected,
    brightness: brightness,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: brightness == Brightness.dark
        ? const Color(0xFF0F1115)
        : const Color(0xFFF5F6F8),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      foregroundColor: scheme.onSurface,
    ),
  );
}

/// 입력창 공통 스타일
InputDecoration fieldDecoration(BuildContext context,
    {required String hint, String? label, IconData? icon}) {
  return InputDecoration(
    hintText: hint,
    labelText: label,
    prefixIcon: icon == null ? null : Icon(icon, size: 20),
    filled: true,
    fillColor: AppColors.subtle(context),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.selected, width: 1.5),
    ),
  );
}
