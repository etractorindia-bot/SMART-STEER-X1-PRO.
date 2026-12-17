import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/cloud/firestore_codec.dart';

void main() {
  test('round-trips Firestore values', () {
    final when = DateTime.utc(2026, 12, 15, 10, 30);
    final data = <String, Object?>{
      'name': 'North plot',
      'length': 100.0,
      'passes': 29,
      'working': true,
      'jobId': null,
      'at': when,
      'field': {'width': 60.0, 'headland': 6.0},
      'tags': ['a', 'b'],
    };
    final encoded = encodeFields(data);
    expect(encoded['passes'], {'integerValue': '29'});
    expect(encoded['length'], {'doubleValue': 100.0});
    final decoded = decodeFields(encoded);
    expect(decoded['name'], 'North plot');
    expect(decoded['length'], 100.0);
    expect(decoded['passes'], 29);
    expect(decoded['working'], true);
    expect(decoded['jobId'], isNull);
    expect(decoded['at'], when);
    expect((decoded['field'] as Map)['width'], 60.0);
    expect(decoded['tags'], ['a', 'b']);
    expect(numOf(decoded, 'passes'), 29.0);
    expect(strOf(decoded, 'missing', 'x'), 'x');
  });

  test('non-finite doubles are rejected', () {
    expect(() => encodeValue(double.nan), throwsArgumentError);
    expect(() => encodeValue(double.infinity), throwsArgumentError);
  });
}
