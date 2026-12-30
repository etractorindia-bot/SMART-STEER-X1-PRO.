import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/gnss/diagnostic_integrity.dart';

void main() {
  final now = DateTime.utc(2026, 12, 27);
  Map<String,String> message(String type, String quality, List<String> p) => {
    'type': type, if (type == 'GGA') 'fixQuality': quality else 'status': quality,
    'latitudeRaw':p[0], 'ns':p[1], 'longitudeRaw':p[2], 'ew':p[3],
  };
  final valid = <List<String>>[
    ['0000','N','00000','E'], ['1900','N','07500','E'],
    ['4500','S','12000','W'], ['8959.9','N','17959.9','E'],
    ['9000','S','18000','W'], ['1234.5','N','12345.6','W'],
  ];
  final invalid = <List<String>>[
    ['9060','N','07500','E'], ['1960','N','07500','E'],
    ['1900','Q','07500','E'], ['1900','N','18001','E'],
    ['1900','N','07500','N'], ['NaN','N','07500','E'],
    ['1900','N','Infinity','W'], ['','N','07500','E'],
  ];
  final qualities = {
    '1':FixDiagnostic.gps, '2':FixDiagnostic.differential,
    '4':FixDiagnostic.rtkFixed, '5':FixDiagnostic.rtkFloat,
  };
  for (final q in qualities.entries) {
    for (final p in valid) {
      test('GGA ${q.key} valid coordinates $p', () {
        expect(diagnoseFix(message('GGA',q.key,p),now,now,connected:true),q.value);
      });
    }
    for (final p in invalid) {
      test('GGA ${q.key} invalid coordinates $p', () {
        expect(diagnoseFix(message('GGA',q.key,p),now,now,connected:true),FixDiagnostic.positionUnavailable);
      });
    }
    for (final age in [-1,0,10000,10001,60000]) {
      test('GGA ${q.key} age $age ms', () {
        expect(diagnoseFix(message('GGA',q.key,valid.first),now.subtract(Duration(milliseconds:age)),now,connected:true),
          age < 0 ? FixDiagnostic.invalid : age > 10000 ? FixDiagnostic.stale : q.value);
      });
    }
  }
  for (final p in [...valid,...invalid]) {
    test('GGA no fix overrides coordinates $p', () {
      expect(diagnoseFix(message('GGA','0',p),now,now,connected:true),FixDiagnostic.noFix);
    });
    test('RMC void overrides coordinates $p', () {
      expect(diagnoseFix(message('RMC','V',p),now,now,connected:true),FixDiagnostic.noFix);
    });
  }
  for (final p in valid) {
    test('RMC active $p', () => expect(diagnoseFix(message('RMC','A',p),now,now,connected:true),FixDiagnostic.activePosition));
  }
  for (final p in invalid) {
    test('RMC active invalid $p', () => expect(diagnoseFix(message('RMC','A',p),now,now,connected:true),FixDiagnostic.positionUnavailable));
  }
  for (final q in ['','3','6','7','8','99','bad']) {
    test('unsupported GGA quality $q', () => expect(diagnoseFix(message('GGA',q,valid.first),now,now,connected:true),FixDiagnostic.unsupported));
  }
  for (final type in ['GST','GSA','XYZ','']) {
    test('non-position NMEA $type', () => expect(diagnoseFix({'type':type},now,now,connected:true),FixDiagnostic.unsupported));
  }
  test('disconnected RTK sample never appears fixed', () => expect(diagnoseFix(message('GGA','4',valid.first),now,now,connected:false),FixDiagnostic.offline));
  test('missing packet timestamp', () => expect(diagnoseFix(message('GGA','4',valid.first),null,now,connected:true),FixDiagnostic.offline));
  test('recent null packet', () => expect(diagnoseFix(null,now,now,connected:true),FixDiagnostic.invalid));
  test('invalid RMC status', () => expect(diagnoseFix(message('RMC','X',valid.first),now,now,connected:true),FixDiagnostic.invalid));

  List<Map<String,Object?>> rectangle(double lat,double lon) => [
    {'latitude':lat,'longitude':lon,'accuracy':2,'legacy':'kept externally'},
    {'latitude':lat,'longitude':lon+0.001},
    {'latitude':lat+0.001,'longitude':lon+0.001},
    {'latitude':lat+0.001,'longitude':lon},
  ];
  String encode(List<Object?> points) => jsonEncode({'points':points});
  for (final lat in [-60.0,-15.0,0.0,19.0,60.0]) {
    for (final lon in [-150.0,-1.0,75.0,150.0]) {
      test('legacy boundary $lat $lon', () {
        final restored = readStoredBoundary(encode(rectangle(lat,lon)));
        expect(restored, isNotNull);
        expect(restored!.length,4);
        expect(restored.first['accuracy'],2.0);
        expect(restored.first['latitude'],lat);
      });
    }
  }
  for(final payload in ['', '{', 'null', '[]', '{}', '{"points":null}', '{"points":{}}', '{"points":[]}', '{"points":[1,2,3]}']) {
    test('malformed field $payload', () => expect(readStoredBoundary(payload),isNull));
  }
  test('reject oversized field', () => expect(readStoredBoundary(List.filled(262145,'x').join()),isNull));
  test('reject too many points', () => expect(readStoredBoundary(encode(List.filled(501,{'latitude':19,'longitude':75}))),isNull));
  test('reject duplicate point', () {
    final points = rectangle(19,75);
    points[2] = points[1];
    expect(readStoredBoundary(encode(points)),isNull);
  });
  test('reject self intersection', () {
    final p = rectangle(19,75);
    expect(readStoredBoundary(encode([p[0],p[2],p[1],p[3]])),isNull);
  });
  test('reject invalid coordinate', () {
    final p = rectangle(19,75);
    p[1]['latitude'] = 91;
    expect(readStoredBoundary(encode(p)),isNull);
  });
  test('reject string coordinate', () {
    final p = rectangle(19,75);
    p[1]['latitude'] = '19';
    expect(readStoredBoundary(encode(p)),isNull);
  });
  test('ignore invalid optional accuracy without altering position', () {
    final p = rectangle(19,75);
    p.first['accuracy'] = -1;
    final restored = readStoredBoundary(encode(p));
    expect(restored, isNotNull);
    expect(restored!.first['accuracy'],isNull);
  });
}
