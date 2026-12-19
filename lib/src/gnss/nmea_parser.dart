/// Read-only NMEA decoder. No actuator interface.
class NmeaParser {
  static Map<String, String>? parse(String line) {
    final s = line.trim();
    final star = s.indexOf('*');
    if (!s.startsWith(r'$') || star < 6 || star != s.length - 3) return null;
    final body = s.substring(1, star);
    var checksum = 0;
    for (final c in body.codeUnits) { checksum ^= c; }
    if (int.tryParse(s.substring(star + 1), radix: 16) != checksum) return null;
    final f = body.split(',');
    final type = f.first.substring(f.first.length - 3);
    final keys = switch (type) {
      'GGA' => ['utc','latitudeRaw','ns','longitudeRaw','ew','fixQuality','satellites','hdop','altitude'],
      'RMC' => ['utc','status','latitudeRaw','ns','longitudeRaw','ew','speedKnots','course','date'],
      'GSA' => ['mode','fixType'],
      'GST' => ['utc','rms','major','minor','orientation','latitudeSigma','longitudeSigma','altitudeSigma'],
      _ => <String>[],
    };
    if (keys.isEmpty || f.length <= keys.length) return null;
    return {'type':type, for(var i=0;i<keys.length;i++) keys[i]:f[i+1]};
  }
}
