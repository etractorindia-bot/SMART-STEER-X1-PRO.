import 'package:sqflite/sqflite.dart';

/// Local-only records. No automatic GPS collection or cloud upload.
class OfflineStore {
  Future<Database> open() async {
    final root = await getDatabasesPath();
    return openDatabase('$root/x1pro_v102.db', version: 1,
      onCreate: (db, version) async {
        for (final table in ['fields','missions','gps_logs']) {
          await db.execute('CREATE TABLE $table (id INTEGER PRIMARY KEY AUTOINCREMENT, created_at TEXT NOT NULL, payload TEXT NOT NULL)');
        }
      });
  }
  Future<int> save(String table, String payload) async {
    _validate(table);
    final db = await open();
    return db.insert(table, {'created_at':DateTime.now().toUtc().toIso8601String(),'payload':payload});
  }
  Future<List<Map<String,Object?>>> list(String table) async {
    _validate(table);
    final db = await open();
    return db.query(table, orderBy:'id DESC', limit:100);
  }
  void _validate(String table) {
    if (!['fields','missions','gps_logs'].contains(table)) {
      throw ArgumentError('Unknown record type');
    }
  }
}
