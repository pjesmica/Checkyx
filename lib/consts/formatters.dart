String _two(int n) => n.toString().padLeft(2, '0');

/// 14:05:33
String formatTime(DateTime d) =>
    '${_two(d.hour)}:${_two(d.minute)}:${_two(d.second)}';

/// 09.11.2026. 14:05
String formatDateTime(DateTime d) =>
    '${_two(d.day)}.${_two(d.month)}.${d.year}. ${_two(d.hour)}:${_two(d.minute)}';

/// 09.11. 14:05:33
String formatShort(DateTime d) =>
    '${_two(d.day)}.${_two(d.month)}. ${formatTime(d)}';
