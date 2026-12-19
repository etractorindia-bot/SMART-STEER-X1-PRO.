import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/gnss/precision_diagnostics.dart';
void main(){
 test('coordinate conversion',(){expect(decimalCoordinate('4807.038','N',latitude:true),closeTo(48.1173,0.000001));});
 test('invalid minutes',(){expect(decimalCoordinate('4860','N',latitude:true),isNull);});
 test('southern hemisphere',(){expect(decimalCoordinate('1200','S',latitude:true),-12);});
 test('stationary tilt',(){expect(tilt(0,0,9.81),[0.0,0.0]);});
 test('invalid acceleration',(){expect(tilt(0,0,0),isNull);});
 test('coverage separate from completion',(){expect(coverage(0.32,0.60),closeTo(53.3333,0.001));});
}
