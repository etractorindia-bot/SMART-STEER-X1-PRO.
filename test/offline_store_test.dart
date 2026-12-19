import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/storage/offline_store.dart';

void main() {
  test('reject unsupported write table', () async {
    await expectLater(OfflineStore().save('unknown', '{}'), throwsArgumentError);
  });
  test('reject unsupported read table', () async {
    await expectLater(OfflineStore().list('unknown'), throwsArgumentError);
  });
}
