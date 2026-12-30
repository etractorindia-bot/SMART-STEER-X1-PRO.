import 'dart:convert';

import '../ultra_readiness.dart';
import 'field_geometry.dart';
import 'mapping_validation.dart';
import 'precision_diagnostics.dart';

/// Receiver status is diagnostic only; it never authorizes steering.
enum FixDiagnostic {
  offline, stale, invalid, noFix, positionUnavailable, gps, differential,
  rtkFloat, rtkFixed, activePosition, unsupported,
}

FixDiagnostic diagnoseFix(Map<String, String>? message, DateTime? received,
    DateTime now, {required bool connected}) {
  switch (receiverQuality(received, now, connected: connected)) {
    case SampleQuality.offline: return FixDiagnostic.offline;
    case SampleQuality.stale: return FixDiagnostic.stale;
    case SampleQuality.invalid: return FixDiagnostic.invalid;
    case SampleQuality.recent: break;
  }
  if (message == null) return FixDiagnostic.invalid;
  final type = message['type'];
  if (type != 'GGA' && type != 'RMC') return FixDiagnostic.unsupported;
  final status = message['status'];
  final quality = message['fixQuality'];
  if (type == 'RMC') {
    if (status == 'V') return FixDiagnostic.noFix;
    if (status != 'A') return FixDiagnostic.invalid;
  } else {
    if (quality == '0') return FixDiagnostic.noFix;
    if (!['1', '2', '4', '5'].contains(quality)) return FixDiagnostic.unsupported;
  }
  final lat = decimalCoordinate(message['latitudeRaw'], message['ns'], latitude: true);
  final lon = decimalCoordinate(message['longitudeRaw'], message['ew'], latitude: false);
  if (lat == null || lon == null) return FixDiagnostic.positionUnavailable;
  if (type == 'RMC') return FixDiagnostic.activePosition;
  return switch (quality) {
    '1' => FixDiagnostic.gps,
    '2' => FixDiagnostic.differential,
    '4' => FixDiagnostic.rtkFixed,
    '5' => FixDiagnostic.rtkFloat,
    _ => FixDiagnostic.unsupported,
  };
}

/// Validate legacy stored fields before opening them. Never mutates storage.
/// Other metadata keys are intentionally ignored, preserving old records.
List<GeoPoint>? readStoredBoundary(String payload) {
  if (payload.length > 262144) return null;
  try {
    final decoded = jsonDecode(payload);
    if (decoded is! Map || decoded['points'] is! List) return null;
    final raw = decoded['points'] as List;
    if (raw.length < 3 || raw.length > 500) return null;
    final points = <GeoPoint>[];
    for (final point in raw) {
      if (point is! Map) return null;
      final lat = point['latitude'], lon = point['longitude'];
      if (lat is! num || lon is! num) return null;
      final p = <String,double>{'latitude':lat.toDouble(),'longitude':lon.toDouble()};
      if (!validPoint(p)) return null;
      final accuracy = point['accuracy'];
      if (accuracy is num && accuracy.isFinite && accuracy >= 0) {
        p['accuracy'] = accuracy.toDouble();
      }
      points.add(p);
    }
    return boundaryError(points) == null ? points : null;
  } on FormatException {
    return null;
  }
}
