import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/gnss/field_geometry.dart';
void main() {
  test('missing latitude', () => expect(validPoint({'longitude':0}), false));
  test('missing longitude', () => expect(validPoint({'latitude':0}), false));
  test('NaN latitude', () => expect(validPoint({'latitude':double.nan,'longitude':0}), false));
  test('infinite longitude', () => expect(validPoint({'latitude':0,'longitude':double.infinity}), false));
  test('longitude outside range', () => expect(validPoint({'latitude':0,'longitude':181}), false));
  test('boundary coordinates', () => expect(validPoint({'latitude':-90,'longitude':180}), true));
  test('empty local projection', () => expect(localPoints([]).isEmpty, true));
  test('invalid projection', () => expect(localPoints([{'latitude':91,'longitude':0}]).isEmpty, true));
  test('empty area', () => expect(polygonArea([]), 0));
  test('empty track', () => expect(trackLength([]), 0));
  test('negative accuracy', () => expect(accuracyLabel(-1), 'Unavailable'));
  test('nonfinite accuracy', () => expect(accuracyLabel(double.infinity), 'Unavailable'));
  test('good accuracy boundary', () => expect(accuracyLabel(2), 'Good phone fix'));
  test('approximate accuracy boundary', () => expect(accuracyLabel(10), 'Approximate boundary'));
  test('above approximate threshold', () => expect(accuracyLabel(10.01), 'Low accuracy'));
}
