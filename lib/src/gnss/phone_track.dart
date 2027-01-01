import 'dart:collection';
import 'dart:convert';

import 'field_geometry.dart';
import 'mapping_validation.dart';

/// One local sketch with breaks at recording pauses and gaps in GPS reception.
class PhoneTrack {
  static const limit = 2000;
  final _points = <GeoPoint>[];
  final _starts = <int>{};
  late final List<GeoPoint> points = UnmodifiableListView(_points);
  late final Set<int> starts = UnmodifiableSetView(_starts);
  DateTime? _lastFix;
  bool _newSection = true;
  bool _gapPending = false;
  double _metres = 0;
  double get metres => _metres;
  int _savedCount = 0;
  bool get dirty => points.length != _savedCount;
  bool get full => points.length >= limit;
  bool get empty => points.isEmpty;
  int rejected = 0;
  int stationary = 0;
  String status = 'Waiting for phone GPS';

  void pause() {
    _newSection = true;
    status = 'Waiting for phone GPS';
  }

  void _append(GeoPoint p, bool split) {
    if (split || empty) {
      _starts.add(points.length);
    } else {
      _metres += trackLength([points.last, p]);
    }
    _points.add(Map<String, double>.unmodifiable(p));
  }

  void record(GeoPoint point, DateTime timestamp, DateTime now, double speed) {
    if (full) return;
    final gap = _lastFix == null ? null : timestamp.difference(_lastFix!);
    final split = _newSection || _gapPending || gap == null || gap > const Duration(seconds: 10);
    var reason = gpsRejection(point, point['accuracy'] ?? double.nan,
        now.difference(timestamp));
    if (reason == null && gap != null && gap <= Duration.zero) {
      reason = 'Out-of-order GPS fix';
    }
    if (reason == null) {
      _lastFix = timestamp;
    }
    if (reason == null && !_newSection && speed.isFinite && speed >= 0 && speed < 0.2) {
      reason = 'Stationary GPS drift';
      stationary++;
    }
    if (reason == null && !split && trackLength([points.last, point]) < 2) {
      reason = 'Movement below 2 m';
    }
    if (reason != null) {
      if (reason == 'Stationary GPS drift' && split) {
        _gapPending = true;
      }
      status = reason;
      rejected++;
      return;
    }
    _append(point, split);
    _newSection = false;
    _gapPending = false;
    status = 'Point accepted';
  }

  String encode() => jsonEncode({
    'source': 'phone_track',
    'points': points,
    'sectionStarts': starts.toList()..sort(),
  });

  /// A failed write must leave the draft intact. A later point remains dirty.
  Future<void> save(Future<void> Function(String) write) async {
    if (!dirty) return;
    final count = points.length;
    await write(encode());
    _savedCount = count;
  }

  static PhoneTrack? decode(String payload) {
    if (payload.length > 524288) return null;
    try {
      final raw = jsonDecode(payload);
      if (raw is! Map || raw['source'] != 'phone_track') return null;
      final list = raw['points'];
      if (list is! List || list.isEmpty || list.length > limit) return null;
      final offsets = raw.containsKey('sectionStarts') ? raw['sectionStarts'] : [0];
      if (offsets is! List || offsets.isEmpty || offsets.first != 0 ||
          offsets.length > list.length) return null;
      final breaks = <int>{};
      var previous = -1;
      for (final index in offsets) {
        if (index is! int || index <= previous || index >= list.length) return null;
        previous = index;
        breaks.add(index);
      }
      final track = PhoneTrack();
      for (final row in list) {
        if (row is! Map) return null;
        final lat = row['latitude'], lon = row['longitude'], acc = row['accuracy'];
        if (lat is! num || lon is! num) return null;
        final p = {'latitude': lat.toDouble(), 'longitude': lon.toDouble()};
        if (!validPoint(p)) return null;
        if (acc != null) {
          if (acc is! num || !acc.isFinite || acc < 0) return null;
          p['accuracy'] = acc.toDouble();
        }
        track._append(p, breaks.contains(track.points.length));
      }
      track._savedCount = list.length;
      return track;
    } on FormatException {
      return null;
    }
  }

  /// Only validated numeric values, with no account data or free-text fields.
  String csv() {
    final rows = ['point,section,latitude,longitude,accuracy_m'];
    var section = 0;
    for (var i = 0; i < points.length; i++) {
      if (starts.contains(i)) section++;
      final p = points[i];
      rows.add([i + 1, section, p['latitude'], p['longitude'],
          p['accuracy'] ?? ''].join(','));
    }
    return rows.join('\r\n');
  }
}
