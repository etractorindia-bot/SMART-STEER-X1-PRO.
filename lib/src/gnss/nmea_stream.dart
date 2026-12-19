import 'nmea_parser.dart';

/// Bounded ASCII line framing for fragmented receiver packets.
class NmeaStream {
  String _line = '';
  int accepted = 0;
  int rejected = 0;
  Map<String, String>? latest;
  DateTime? receivedAt;

  void add(List<int> bytes) {
    for (final byte in bytes) {
      if (byte == 36) {
        _line = String.fromCharCode(byte);
      } else if (byte == 10 || byte == 13) {
        if (_line.isEmpty) continue;
        final parsed = NmeaParser.parse(_line);
        _line = '';
        if (parsed == null) {
          rejected++;
        } else {
          accepted++;
          latest = parsed;
          receivedAt = DateTime.now();
        }
      } else if (_line.isNotEmpty) {
        if (byte < 32 || byte > 126 || _line.length >= 256) {
          _line = '';
          rejected++;
        } else {
          _line += String.fromCharCode(byte);
        }
      }
    }
  }
}
