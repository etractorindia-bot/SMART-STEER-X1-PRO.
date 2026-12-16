String formatDuration(double seconds) {
  if (!seconds.isFinite || seconds < 0) return '--';
  final s = seconds.round();
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = s % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(sec)}' : '${two(m)}:${two(sec)}';
}

String formatDistance(double metres) => metres >= 1000
    ? '${(metres / 1000).toStringAsFixed(2)} km'
    : '${metres.toStringAsFixed(0)} m';

String formatAcres(double m2) => '${(m2 / 4046.8564224).toStringAsFixed(2)} ac';

String formatHectares(double m2) => '${(m2 / 10000).toStringAsFixed(2)} ha';

/// Trims trailing zeros: 1.80 -> "1.8", 100.0 -> "100".
String formatNumber(double v) {
  var s = v.toStringAsFixed(2);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '');
    if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  }
  return s;
}

/// Round-trip text for editable fields; do not round saved field settings.
String formatInputNumber(double v) {
  final s = v.toString();
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}
