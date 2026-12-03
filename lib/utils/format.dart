String _two(int n) => n.toString().padLeft(2, '0');

/// 12.02 15:03
String formatShort(DateTime t) =>
    '${_two(t.month)}.${_two(t.day)} ${_two(t.hour)}:${_two(t.minute)}';

/// 2026.12.02 15:03
String formatFull(DateTime t) => '${t.year}.${formatShort(t)}';

String formatCoord(double lat, double lng) =>
    '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}';
