import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/gnss/diagnostic_csv.dart';
void main() {
  test('quotes commas and quotes', () {
    expect(diagnosticCell('a,"b"'), '"a,""b"""');
  });
  test('neutralizes formula', () {
    expect(diagnosticCell('=1+1'), '"\'=1+1"');
  });
  test('empty export has header', () {
    expect(diagnosticCsv([]), 'created_at,payload');
  });
}
