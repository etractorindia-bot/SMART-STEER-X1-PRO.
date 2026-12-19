import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/storage/offline_store.dart';

void main() {
  test('queue rejects empty record ID', () async {
    await expectLater(OfflineStore().enqueue('', 'user', '{}'), throwsArgumentError);
  });
  test('queue rejects empty owner', () async {
    await expectLater(OfflineStore().enqueue('record', '', '{}'), throwsArgumentError);
  });
  test('queue rejects oversized payload', () async {
    await expectLater(OfflineStore().enqueue('record', 'user', List.filled(8193, 'x').join()), throwsArgumentError);
  });
}
