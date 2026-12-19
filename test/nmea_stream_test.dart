import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/gnss/nmea_stream.dart';

void main() {
  const sample = r'$GPGGA,123519,4807.038,N,01131.000,E,1,08,0.9,545.4,M,46.9,M,,*47';
  test('fragmented valid sentence', () {
    final stream = NmeaStream();
    stream.add(sample.substring(0, 20).codeUnits);
    expect(stream.accepted, 0);
    stream.add([...sample.substring(20).codeUnits, 13, 10]);
    expect(stream.accepted, 1);
    expect(stream.latest?['fixQuality'], '1');
  });
  test('rejects bad checksum and recovers', () {
    final stream = NmeaStream();
    stream.add([...r'$GPGGA,invalid*00'.codeUnits, 10, ...sample.codeUnits, 10]);
    expect(stream.rejected, 1);
    expect(stream.accepted, 1);
  });
  test('bounds oversized lines', () {
    final stream = NmeaStream();
    stream.add([36, ...List.filled(300, 65), 10]);
    expect(stream.rejected, 1);
    expect(stream.latest, isNull);
  });
}
