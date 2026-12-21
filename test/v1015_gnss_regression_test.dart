import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/gnss/field_geometry.dart';
import 'package:steer/src/gnss/nmea_parser.dart';
String sentence(String body) {
 final checksum=body.codeUnits.fold<int>(0,(a,b)=>a^b);
 return '\$'+body+'*'+checksum.toRadixString(16).padLeft(2,'0');
}
void main(){
 for(final lat in [-89.0,-45.0,0.0,19.0,45.0,89.0]){
  for(final lon in [-179.0,-90.0,0.0,75.0,179.0]){
   test('local northward distance at $lat,$lon',(){
    final points=[{'latitude':lat,'longitude':lon},{'latitude':lat+0.001,'longitude':lon}];
    expect(trackLength(points),closeTo(111.195,0.001));
   });
  }
 }
 for(final talker in ['GP','GN','GL','GA','GB']){
  test('$talker GGA valid checksum',(){
   final result=NmeaParser.parse(sentence('${talker}GGA,120000,1900,N,07500,E,4,12,0.8,500'));
   expect(result?['fixQuality'],'4');expect(result?['satellites'],'12');
  });
  test('$talker RMC status retained',(){
   final result=NmeaParser.parse(sentence('${talker}RMC,120000,V,1900,N,07500,E,0,0,211226'));
   expect(result?['status'],'V');
  });
  test('$talker corrupted payload rejected',(){
   final s=sentence('${talker}GGA,120000,1900,N,07500,E,4,12,0.8,500');
   expect(NmeaParser.parse(s.replaceFirst(',4,',',5,')),isNull);
  });
  test('$talker truncated GGA rejected',(){
   expect(NmeaParser.parse(sentence('${talker}GGA,120000')),isNull);
  });
 }
}
