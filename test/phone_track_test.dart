import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/field_validation.dart';
import 'package:steer/src/gnss/field_geometry.dart';
import 'package:steer/src/gnss/phone_track.dart';
import 'package:steer/src/settings.dart';
import 'package:steer/src/ui/strings.dart';
import 'package:steer/src/ui/track_review.dart';

GeoPoint p(double metres, [double accuracy = 1]) =>
    {'latitude': metres / 111195, 'longitude': 0, 'accuracy': accuracy};

void main() {
  final t = DateTime.utc(2027);
  late PhoneTrack track;
  setUp(() { track = PhoneTrack(); });
  void add(double metres, int seconds, {double speed = 1, int delay = 0}) {
    final fix = t.add(Duration(seconds: seconds));
    track.record(p(metres), fix, fix.add(Duration(seconds: delay)), speed);
  }

  test('empty draft', () {
    expect(track.empty, isTrue);
    expect(track.dirty, isFalse);
    expect(track.metres, 0);
    expect(track.starts, isEmpty);
  });
  test('start at rest without inventing distance', () {
    add(1, 0, speed: 0);
    expect(track.points, hasLength(1));
    expect(track.metres, 0);
    expect(track.dirty, isTrue);
  });
  test('open path does not close back to start', () {
    add(0, 0); add(7, 1); add(17, 2);
    expect(track.metres, closeTo(17, 1e-6));
    expect(track.starts, {0});
  });
  test('pause excludes unrecorded movement', () {
    add(0, 0); add(10, 1); track.pause(); add(200, 2); add(210, 3);
    expect(track.starts, {0, 2});
    expect(track.metres, closeTo(20, 1e-6));
  });
  test('multiple pauses produce no empty sections', () {
    add(0, 0); track.pause(); track.pause();
    expect(track.starts, {0});
    add(200, 1);
    expect(track.starts, {0, 1});
  });
  test('ten seconds still joins', () {
    add(0, 0); add(20, 10);
    expect(track.metres, closeTo(20, 1e-6));
  });
  test('long signal gap breaks the line', () {
    add(0, 0); add(200, 11);
    expect(track.starts, {0, 1});
    expect(track.metres, 0);
  });
  test('gap through stationary drift remains separated', () {
    add(0, 0); add(200, 12, speed: 0); add(210, 13);
    expect(track.stationary, 1);
    expect(track.metres, 0);
    expect(track.starts, {0, 1});
  });
  test('short movement and stationary samples have separate counters', () {
    add(0, 0); add(1, 1); add(10, 2, speed: 0.1);
    expect(track.rejected, 2);
    expect(track.stationary, 1);
    expect(track.points, hasLength(1));
  });
  test('duplicate and reversed timestamps are rejected', () {
    add(0, 3); add(10, 3); add(20, 2);
    expect(track.rejected, 2);
    expect(track.status, 'Out-of-order GPS fix');
  });
  test('stale data does not bridge a gap', () {
    add(0, 0); add(50, 9, delay: 11); add(100, 20);
    expect(track.metres, 0);
    expect(track.points, hasLength(2));
  });
  test('future fix is not used as time baseline', () {
    add(100, 50, delay: -1); add(0, 3);
    expect(track.points.single, p(0));
  });
  for (final a in [-1.0, 10.01, double.infinity, double.nan]) {
    test('invalid recording accuracy $a', () {
      track.record(p(0, a), t, t, 1);
      expect(track.empty, isTrue);
      expect(track.rejected, 1);
    });
  }
  test('input and returned views cannot mutate the track', () {
    final point = p(0);
    track.record(point, t, t, 1);
    point.clear();
    expect(track.points.single, p(0));
    expect(() => track.points.clear(), throwsUnsupportedError);
    expect(() => track.points.first.clear(), throwsUnsupportedError);
    expect(() => track.starts.clear(), throwsUnsupportedError);
  });
  test('bounded track survives save and load at capacity', () {
    for (var i = 0; i <= 2000; i++) {
      add(i * 3.0, i);
    }
    expect(track.points, hasLength(2000));
    expect(PhoneTrack.decode(track.encode())!.full, isTrue);
  });
  test('loading prior version ignores unrelated metadata', () {
    final old = PhoneTrack.decode(jsonEncode({
      'source': 'phone_track', 'points': [p(0), p(5)], 'note': '=unsafe',
    }))!;
    expect(old.dirty, isFalse);
    expect(old.starts, {0});
    expect(old.metres, closeTo(5, 1e-6));
    expect(old.csv(), isNot(contains('unsafe')));
  });
  test('CSV section numbering is one based and stable', () {
    add(0, 0); track.pause(); add(3, 1);
    final restored = PhoneTrack.decode(track.encode())!;
    expect(restored.csv(), track.csv());
    final rows = restored.csv().split('\r\n');
    expect(rows, hasLength(3));
    expect(rows[1], startsWith('1,1,'));
    expect(rows[2], startsWith('2,2,'));
    expect(restored.metres, 0);
  });
  test('legacy coordinates retain their sign and missing accuracy stays empty', () {
    final log = PhoneTrack.decode('{"source":"phone_track","points":[{"latitude":-22,"longitude":-73}]}')!;
    expect(log.csv().split('\r\n').last, '1,1,-22.0,-73.0,');
  });
  test('failed write retains the unsaved recording for retry', () async {
    add(0, 0);
    await expectLater(track.save((_) async { throw StateError('full'); }),
        throwsStateError);
    expect(track.dirty, isTrue);
    var calls = 0;
    await track.save((_) async { calls++; });
    await track.save((_) async { calls++; });
    expect(calls, 1);
    expect(track.dirty, isFalse);
  });
  test('in-flight write cannot mark a later point as saved', () async {
    add(0, 0);
    final gate = Completer<void>();
    final saving = track.save((_) => gate.future);
    add(3, 1);
    gate.complete();
    await saving;
    expect(track.dirty, isTrue);
  });
  for (final invalid in <Object?>[null, [], [1], [0, 0], [0, -1], [0, 2], [0, 1.5], ['0']]) {
    test('reject invalid breaks $invalid', () {
      expect(PhoneTrack.decode(jsonEncode({
        'source': 'phone_track', 'points': [p(0), p(5)], 'sectionStarts': invalid,
      })), isNull);
    });
  }
  for (final value in ['{', 'null', '[]', '{}',
      '{"source":"phone","points":[{"latitude":0,"longitude":0}]}',
      '{"source":"phone_track","points":[]}',
      '{"source":"phone_track","points":[{"latitude":91,"longitude":0}]}',
      '{"source":"phone_track","points":[{"latitude":0,"longitude":-181}]}',
      '{"source":"phone_track","points":[{"latitude":"1","longitude":1}]}',
      '{"source":"phone_track","points":[{"latitude":1,"longitude":2,"accuracy":-2}]}']) {
    test('reject malformed record $value', () {
      expect(PhoneTrack.decode(value), isNull);
    });
  }
  test('large imports are bounded', () {
    expect(PhoneTrack.decode(jsonEncode({
      'source': 'phone_track', 'points': List.filled(2001, p(0)),
    })), isNull);
    expect(PhoneTrack.decode(List.filled(524289, ' ').join()), isNull);
  });
  for (final lang in AppLang.values) {
    testWidgets('saved review in ${lang.name} on small phone', (tester) async {
      settings.lang = lang;
      addTearDown(() { settings.lang = AppLang.en; });
      await tester.binding.setSurfaceSize(const Size(320, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      add(0, 0); add(14, 1); track.pause(); add(200, 2);
      await tester.pumpWidget(MaterialApp(home: TrackReview(track: track, id: 42)));
      expect(find.text('14.0 m'), findsOneWidget);
      expect(find.text(['Track #42', 'मार्ग #42', 'मार्ग #42'][lang.index]), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await tester.tap(find.byIcon(Icons.zoom_out_map));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(FieldValidation.physicalSteeringEnabled, isFalse);
    });
  }
}
