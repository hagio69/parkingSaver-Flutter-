/// 층 이름 ↔ 숫자 레벨 변환
/// 레벨: 1층=1, 2층=2 … / B1=-1, B2=-2 … (0층 없음)
class FloorUtils {
  static const aboveGround = ['1층', '2층', '3층', '4층', '5층'];
  static const underground = ['B1', 'B2', 'B3', 'B4', 'B5'];

  static bool isPreset(String floor) =>
      aboveGround.contains(floor) || underground.contains(floor);

  /// "B2", "b2", "지하2", "지하 2층" → -2 / "3층", "3", "3F" → 3 / 그 외(M층 등) → null
  static int? toLevel(String floor) {
    final s = floor.trim().toUpperCase().replaceAll(' ', '');
    if (s.isEmpty) return null;
    final under = RegExp(r'^(B|지하)(\d+)').firstMatch(s);
    if (under != null) {
      final n = int.parse(under.group(2)!);
      return n == 0 ? null : -n;
    }
    final above = RegExp(r'^(\d+)').firstMatch(s);
    if (above != null) {
      final n = int.parse(above.group(1)!);
      return n == 0 ? null : n;
    }
    return null;
  }

  static String fromLevel(int level) => level > 0 ? '$level층' : 'B${-level}';

  /// 레벨을 steps 만큼 이동 (0층을 건너뜀). 예: shift(1, -1) == -1 (1층 → B1)
  static int shift(int level, int steps) {
    final idx = level > 0 ? level - 1 : level; // 1층→0, B1→-1
    final moved = idx + steps;
    return moved >= 0 ? moved + 1 : moved;
  }

  /// 직접 입력값 정리: "6" → "6층", "b7" → "B7", "지하7" → "B7", 그 외는 그대로
  static String normalize(String input) {
    final s = input.trim();
    if (s.isEmpty) return s;
    if (RegExp(r'^\d+$').hasMatch(s)) return '$s층';
    final level = toLevel(s);
    if (level != null && level < 0) return 'B${-level}';
    if (level != null && RegExp(r'^\d+\s*[Ff]$').hasMatch(s)) return '$level층';
    return s;
  }
}
