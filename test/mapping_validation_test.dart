import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/gnss/mapping_validation.dart';
import 'package:steer/src/gnss/field_geometry.dart';

GeoPoint p(double x,double y)=>{'latitude':x,'longitude':y};
void main(){
 final a=p(19,75), b=p(19.001,75), c=p(19.001,75.001), d=p(19,75.001);
 test('fresh accurate fix',()=>expect(gpsRejection(a,10,Duration.zero),isNull));
 test('poor accuracy',()=>expect(gpsRejection(a,15.2,Duration.zero),isNotNull));
 test('negative accuracy',()=>expect(gpsRejection(a,-1,Duration.zero),isNotNull));
 test('nonfinite accuracy',()=>expect(gpsRejection(a,double.nan,Duration.zero),isNotNull));
 test('stale fix',()=>expect(gpsRejection(a,1,const Duration(seconds:11)),isNotNull));
 test('future fix',()=>expect(gpsRejection(a,1,const Duration(seconds:-11)),isNotNull));
 test('invalid coordinate',()=>expect(gpsRejection(p(91,75),1,Duration.zero),isNotNull));
 test('valid rectangle',()=>expect(boundaryError([a,b,c,d]),isNull));
 test('valid triangle',()=>expect(boundaryError([a,b,c]),isNull));
 test('too few vertices',()=>expect(boundaryError([a,b]),isNotNull));
 test('duplicate vertex',()=>expect(boundaryError([a,b,c,a]),isNotNull));
 test('crossing polygon',()=>expect(boundaryError([a,c,b,d]),isNotNull));
 test('invalid polygon coordinate',()=>expect(boundaryError([a,b,p(100,75)]),isNotNull));
 test('zero area polygon',()=>expect(boundaryError([a,b,p(19.002,75)]),isNotNull));
}
