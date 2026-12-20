import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/gnss/field_geometry.dart';
void main(){
 final square=<GeoPoint>[{'latitude':0,'longitude':0},{'latitude':0,'longitude':0.001},{'latitude':0.001,'longitude':0.001},{'latitude':0.001,'longitude':0}];
 test('local square area',()=>expect(polygonArea(square),closeTo(12364,2)));
 test('short polygon',()=>expect(polygonArea(square.take(2).toList()),0));
 test('invalid coordinate',()=>expect(validPoint({'latitude':91,'longitude':0}),false));
 test('accuracy threshold',()=>expect(accuracyLabel(25.3),'Low accuracy'));
 test('track distance',()=>expect(trackLength(square),closeTo(333.585,0.01)));
}
