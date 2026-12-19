import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/gnss/nmea_parser.dart';

String sentence(String body) {
  final checksum = body.codeUnits.fold<int>(0, (a, b) => a ^ b);
  return r'}

void main() {
  test('RMC status and speed', () {
    final p = NmeaParser.parse(sentence('GPRMC,123519,A,4807.038,N,01131.000,E,022.4,084.4,230394'));
    expect(p?['status'], 'A');
    expect(p?['speedKnots'], '022.4');
  });
  test('GSA fix type', () {
    expect(NmeaParser.parse(sentence('GPGSA,A,3'))?['fixType'], '3');
  });
  test('GST latitude sigma', () {
    expect(NmeaParser.parse(sentence('GPGST,123519,1,2,3,4,5,6,7'))?['latitudeSigma'], '5');
  });
  test('valid GGA checksum and fields', () {
    final p = NmeaParser.parse(r'$GPGGA,123519,4807.038,N,01131.000,E,1,08,0.9,545.4,M,46.9,M,,*47');
    expect(p?['fixQuality'], '1');
    expect(p?['satellites'], '08');
  });
  test('reject invalid checksum and malformed input', () {
    expect(NmeaParser.parse(r'$GPGGA,123519*00'), isNull);
    expect(NmeaParser.parse('bad'), isNull);
  });
}
 + body + '*' + checksum.toRadixString(16).padLeft(2, '0');
}

void main() {
  test('RMC status and speed', () {
    final p = NmeaParser.parse(sentence('GPRMC,123519,A,4807.038,N,01131.000,E,022.4,084.4,230394'));
    expect(p?['status'], 'A');
    expect(p?['speedKnots'], '022.4');
  });
  test('GSA fix type', () {
    expect(NmeaParser.parse(sentence('GPGSA,A,3'))?['fixType'], '3');
  });
  test('GST latitude sigma', () {
    expect(NmeaParser.parse(sentence('GPGST,123519,1,2,3,4,5,6,7'))?['latitudeSigma'], '5');
  });
  test('valid GGA checksum and fields', () {
    final p = NmeaParser.parse(r'$GPGGA,123519,4807.038,N,01131.000,E,1,08,0.9,545.4,M,46.9,M,,*47');
    expect(p?['fixQuality'], '1');
    expect(p?['satellites'], '08');
  });
  test('reject invalid checksum and malformed input', () {
    expect(NmeaParser.parse(r'$GPGGA,123519*00'), isNull);
    expect(NmeaParser.parse('bad'), isNull);
  });
}
