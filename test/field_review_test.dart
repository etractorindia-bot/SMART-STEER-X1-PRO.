import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/field_validation.dart';
import 'package:steer/src/gnss/diagnostic_integrity.dart';
import 'package:steer/src/gnss/field_geometry.dart';
import 'package:steer/src/gnss/field_review.dart';
import 'package:steer/src/settings.dart';
import 'package:steer/src/ui/field_review_card.dart';
import 'package:steer/src/ui/strings.dart';

GeoPoint corner(double x, double y, [double accuracy = 2]) => {
  'latitude': y / 111195,
  'longitude': x / 111195,
  'accuracy': accuracy,
};

void main() {
  final square = [corner(0, 0), corner(100, 0), corner(100, 100), corner(0, 100)];
  final field = FieldReview(square);
  final empty = FieldReview(const []);
  test('one hectare and acre conversion', () {
    expect(field.hectares, closeTo(1, 0.000001));
    expect(field.acres, closeTo(2.471054, 0.000001));
  });
  test('perimeter includes closing side exactly once', () {
    expect(field.perimeter, closeTo(400, 0.00001));
  });
  test('clockwise area is positive', () {
    expect(FieldReview(square.reversed).squareMetres, closeTo(10000, 0.01));
  });
  test('concave field retains its recess', () {
    final outline = FieldReview([...square.take(3), corner(50, 50), square.last]);
    expect(outline.squareMetres, closeTo(7500, 0.01));
  });
  test('crossing boundary hides all estimates', () {
    final crossed = FieldReview([square[0], square[2], square[1], square[3]]);
    expect(crossed.error, 'Self-intersecting boundary');
    expect([crossed.perimeter, crossed.acres, crossed.hectares, crossed.squareMetres],
        everyElement(isNull));
  });
  test('legacy payload round trip', () {
    final restored = readStoredBoundary(jsonEncode({
      'source': 'phone_boundary_preview', 'points': field.points,
    }));
    expect(restored, square);
  });
  test('source edits cannot change a captured snapshot', () {
    final point = corner(0, 0);
    final review = FieldReview([point]);
    point['latitude'] = 30;
    expect(review.points.first['latitude'], 0);
    expect(() => review.points.first.clear(), throwsUnsupportedError);
    expect(() => review.points.clear(), throwsUnsupportedError);
  });
  test('undo keeps original snapshot intact', () {
    expect(field.undo().squareMetres, closeTo(5000, 0.001));
    expect(field.points, hasLength(4));
    expect(empty.undo(), same(empty));
  });
  test('two corners have no closed perimeter', () {
    expect(field.undo().undo().perimeter, isNull);
  });
  test('GPS offline', () => expect(empty.captureIssue(null, null), isNotNull));
  test('exact threshold accepted', () {
    expect(empty.capture(corner(0, 0, 10), const Duration(seconds: 10)).points,
        hasLength(1));
  });
  test('just stale rejected at capture', () {
    expect(empty.capture(square.first, const Duration(microseconds: 10000001)),
        same(empty));
  });
  test('one microsecond into the future is invalid', () {
    expect(empty.captureIssue(square.first, const Duration(microseconds: -1)),
        'Future GPS fix');
  });
  test('missing accuracy fails closed', () {
    expect(empty.capture(corner(0, 0)..remove('accuracy'), Duration.zero), same(empty));
  });
  for (final value in [-1.0, 10.001, double.nan, double.infinity]) {
    test('reject invalid or imprecise accuracy $value', () {
      expect(empty.capture(corner(0, 0, value), Duration.zero), same(empty));
    });
  }
  test('reject a near-repeat of a non-adjacent corner', () {
    expect(field.capture(corner(0.09, 0), Duration.zero), same(field));
  });
  test('a new corner outside the duplicate tolerance is retained', () {
    expect(field.capture(corner(-0.11, 0), Duration.zero).points, hasLength(5));
  });
  test('500 points stops collection', () {
    final full = FieldReview(List.generate(500, (i) => corner(i.toDouble(), 0)));
    expect(full.captureIssue(corner(501, 0), Duration.zero), 'Point limit reached');
  });
  test('boundary operations do not enable steering', () {
    field.undo().capture(square.last, Duration.zero);
    expect(FieldValidation.physicalSteeringEnabled, isFalse);
  });

  Widget card(FieldReview review, {bool busy = false, bool dirty = true,
      VoidCallback? save}) => MaterialApp(home: Scaffold(
    body: SingleChildScrollView(child: FieldReviewCard(
      review: review, captureIssue: 'Waiting for phone GPS',
      dirty: dirty, busy: busy, onCapture: () {}, onOpen: () {},
      onReset: () {}, onUndo: () {}, onSave: save ?? () {},
    )),
  ));

  for (final lang in AppLang.values) {
    testWidgets('narrow field summary in ${lang.name}', (tester) async {
      settings.lang = lang;
      addTearDown(() { settings.lang = AppLang.en; });
      await tester.binding.setSurfaceSize(const Size(320, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(card(field));
      expect(find.text(['Field boundary', 'खेत की सीमा', 'शेताची सीमा'][lang.index]),
          findsOneWidget);
      expect(find.text('400.0 m'), findsOneWidget);
      expect(find.text('2.471'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('invalid field disables save, leaves open available', (tester) async {
    await tester.pumpWidget(card(empty));
    expect(tester.widget<OutlinedButton>(find.widgetWithText(
        OutlinedButton, 'Save boundary locally')).onPressed, isNull);
    expect(tester.widget<OutlinedButton>(find.widgetWithText(
        OutlinedButton, 'Open saved field')).onPressed, isNotNull);
  });
  testWidgets('busy state disables edits', (tester) async {
    await tester.pumpWidget(card(field, busy: true));
    for (final button in tester.widgetList<OutlinedButton>(find.byType(OutlinedButton))) {
      expect(button.onPressed, isNull);
    }
  });
  testWidgets('valid draft saves once and saved copy disables save', (tester) async {
    var calls = 0;
    await tester.pumpWidget(card(field, save: () { calls++; }));
    await tester.tap(find.text('Save boundary locally'));
    expect(calls, 1);
    await tester.pumpWidget(card(field, dirty: false));
    expect(find.text('Saved on device'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(find.widgetWithText(
        OutlinedButton, 'Save boundary locally')).onPressed, isNull);
  });
}
