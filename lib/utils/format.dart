String _two(int n) => n.toString().padLeft(2, '0');

/// 12.02 15:03
String formatShort(DateTime t) =>
    '${_two(t.month)}.${_two(t.day)} ${_two(t.hour)}:${_two(t.minute)}';

/// 2026.12.02 15:03
String formatFull(DateTime t) => '${t.year}.${formatShort(t)}';

String formatCoord(double lat, double lng) =>
    '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}';

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

/// 2026.12.04 (금)
String formatDate(DateTime t) =>
    '${t.year}.${_two(t.month)}.${_two(t.day)} (${_weekdays[t.weekday - 1]})';

/// 08:37
String formatTime(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
