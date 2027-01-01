import 'package:sqflite/sqflite.dart';
import '../ultra_readiness.dart';

/// Local-only records. No automatic GPS collection or cloud upload.
class OfflineStore {
  Future<Database> open() async {
    final root = await getDatabasesPath();
    return openDatabase('$root/x1pro_v102.db', version: 2,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createQueue(db);
      },
      onCreate: (db, version) async {
        for (final table in ['fields','missions','gps_logs']) {
          await db.execute('CREATE TABLE $table (id INTEGER PRIMARY KEY AUTOINCREMENT, created_at TEXT NOT NULL, payload TEXT NOT NULL)');
        }
        await _createQueue(db);
      });
  }
  static Future<void> _createQueue(Database db) => db.execute(
    'CREATE TABLE sync_queue (record_id TEXT PRIMARY KEY, owner_uid TEXT NOT NULL, created_at TEXT NOT NULL, payload TEXT NOT NULL)');
  Future<void> enqueue(String id, String uid, String payload) async {
    if (id.isEmpty || uid.isEmpty || payload.length > 8192) {
      throw ArgumentError('Invalid sync record');
    }
    final db = await open();
    await db.insert('sync_queue', {'record_id': id, 'owner_uid': uid,
      'created_at': DateTime.now().toUtc().toIso8601String(), 'payload': payload});
  }
  Future<List<Map<String,Object?>>> pending(String uid) async {
    final db = await open();
    return db.query('sync_queue', where: 'owner_uid = ?', whereArgs: [uid], orderBy: 'created_at', limit: 100);
  }
  Future<void> acknowledge(String id, String uid) async {
    final db = await open();
    await db.delete('sync_queue', where: 'record_id = ? AND owner_uid = ?', whereArgs: [id, uid]);
  }
  /// Drops unsent records when their account is deleted.
  Future<void> clearQueue(String uid) async {
    final db = await open();
    await db.delete('sync_queue', where: 'owner_uid = ?', whereArgs: [uid]);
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
  /// Read only, descending keyset pagination avoids skipping existing rows.
  Future<List<Map<String, Object?>>> fieldPage({int limit = 25, int? beforeId}) async {
    if (!validInventoryPage(limit, beforeId)) throw ArgumentError('Invalid page');
    final db = await open();
    return db.query('fields', where: beforeId == null ? null : 'id < ?',
        whereArgs: beforeId == null ? null : [beforeId], orderBy: 'id DESC', limit: limit);
  }
  /// Read only track metadata until the operator opens one specific log.
  Future<List<Map<String, Object?>>> trackPage({int? beforeId}) async {
    if (!validInventoryPage(25, beforeId)) throw ArgumentError('Invalid page');
    final db = await open();
    return db.query('gps_logs', columns: ['id', 'created_at'],
        where: 'instr(payload, ?) > 0${beforeId == null ? "" : " AND id < ?"}',
        whereArgs: ['"phone_track"', if (beforeId != null) beforeId],
        orderBy: 'id DESC', limit: 25);
  }

  Future<String?> trackPayload(int id) async {
    if (id <= 0) return null;
    final db = await open();
    final rows = await db.query('gps_logs', columns: ['payload'],
        where: 'id = ? AND length(payload) <= ?', whereArgs: [id, 524288], limit: 1);
    return rows.isEmpty ? null : rows.first['payload'] as String?;
  }

  Future<int> updateField(int id, String payload) async {
    if (id <= 0 || payload.isEmpty) throw ArgumentError('Invalid field');
    final db = await open();
    return db.update('fields', {'payload': payload}, where: 'id = ?', whereArgs: [id]);
  }
  Future<int> deleteField(int id) async {
    if (id <= 0) throw ArgumentError('Invalid field ID');
    final db = await open();
    return db.delete('fields', where: 'id = ?', whereArgs: [id]);
  }
  void _validate(String table) {
    if (!['fields','missions','gps_logs'].contains(table)) {
      throw ArgumentError('Unknown record type');
    }
  }
}
