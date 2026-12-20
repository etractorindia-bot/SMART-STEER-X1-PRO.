import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/gnss/headland_preview.dart';
void main(){
 test('headland rings stay inside rectangle',(){final rings=headlandRings(100,60,10,1.8);expect(rings.length,6);expect(rings.first.first,greaterThan(0));expect(rings.last.first,lessThan(10));});
 test('headland area',(){expect(nominalHeadlandArea(100,60,10),2800);});
 test('invalid geometry',(){expect(headlandRings(100,60,30,1.8),isEmpty);});
 test('bounded count',(){expect(headlandRings(100,60,10,0.001),isEmpty);});
}
