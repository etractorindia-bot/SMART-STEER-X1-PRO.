import 'dart:math' as math;
double? decimalCoordinate(String? raw, String? hemisphere, {required bool latitude}) {
  final v = double.tryParse(raw ?? '');
  if (v == null || !v.isFinite || v < 0) return null;
  if (!(latitude ? ['N','S'] : ['E','W']).contains(hemisphere)) return null;
  final deg = (v / 100).floor();
  final minutes = v - deg * 100;
  final result = deg + minutes / 60;
  if (minutes >= 60 || result > (latitude ? 90 : 180)) return null;
  return hemisphere == 'S' || hemisphere == 'W' ? -result : result;
}
String fixLabel(String? quality) => switch (quality) {
  '0' => 'No fix', '1' => 'GPS', '2' => 'Differential', '4' => 'RTK fixed (receiver reported)',
  '5' => 'RTK float (receiver reported)', _ => 'Unknown / other',
};
List<double>? tilt(double x,double y,double z) {
  final magnitude = math.sqrt(x*x+y*y+z*z);
  if (!magnitude.isFinite || magnitude < 8 || magnitude > 12) return null;
  return [math.atan2(y,z)*180/math.pi, math.atan2(-x,math.sqrt(y*y+z*z))*180/math.pi];
}
double coverage(double covered,double total) => total.isFinite && covered.isFinite && total > 0 ? (covered/total*100).clamp(0.0,100.0).toDouble() : 0;
