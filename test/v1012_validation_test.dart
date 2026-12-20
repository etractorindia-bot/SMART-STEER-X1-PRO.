import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/field_validation.dart';
void main() {
  for (final x in [0.0, 1.0, double.nan, double.infinity, double.negativeInfinity]) {
    for (final y in [0.0, double.nan, double.infinity]) {
      test('vector $x $y', () => expect(FieldValidation.validVector(x,y,0), x.isFinite && y.isFinite));
    }
  }
  for (final b in [-1,0,1,127,255,256]) {
    test('receiver byte $b', () => expect(FieldValidation.validReceiverBytes([b]), b >= 0 && b <= 255));
  }
  test('oversized packet', () => expect(FieldValidation.validReceiverBytes(List.filled(65537,0)),false));
  test('maximum packet', () => expect(FieldValidation.validReceiverBytes(List.filled(65536,255)),true));
  for (final expected in <String?>[null,'','a','b']) {
    for (final current in <String?>[null,'a','b']) {
      test('sync $expected $current', () => expect(FieldValidation.canSync(expected,current,true), expected != null && expected.isNotEmpty && expected == current));
    }
  }
  test('disabled cloud', () => expect(FieldValidation.canSync('a','a',false),false));
  test('steering remains disabled', () => expect(FieldValidation.physicalSteeringEnabled,false));
}
