import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_info.dart';
import '../models/field_config.dart';
import 'firebase_rest.dart';
import 'firestore_codec.dart';

enum CloudStatus { disabled, signedOut, needsLicence, ready }

class CloudProfile {
  const CloudProfile({
    required this.name,
    required this.email,
    required this.role,
    this.dealerUid,
  });
  final String name;
  final String email;
  final String role;
  final String? dealerUid;
}

class CloudField {
  const CloudField(this.id, this.name, this.config);
  final String id;
  final String name;
  final FieldConfig config;
}

/// Account, licence and data sync with the X1 PRO cloud (Firebase).
/// Every call is optional: the tractor app keeps working offline.
class CloudService extends ChangeNotifier {
  CloudService({FirebaseRest? rest}) : _rest = rest ?? FirebaseRest();

  static const _kSession = 'cloud.session';
  static const _kDeviceId = 'cloud.deviceId';
  static const _kLicence = 'cloud.licence';
  static const _kDeviceName = 'cloud.deviceName';

  final FirebaseRest _rest;
  SharedPreferences? _prefs;

  String deviceId = '';
  String? licenceKey;
  String deviceName = '';
  CloudProfile? profile;
  bool busy = false;
  String? lastError;
  DateTime? lastSync;
  bool _deleting = false;

  bool get enabled => CloudConfig.enabled;
  AuthSession? get session => _rest.session;
  bool get signedIn => _rest.session != null;

  CloudStatus get status {
    if (!enabled) return CloudStatus.disabled;
    if (!signedIn) return CloudStatus.signedOut;
    if (licenceKey == null) return CloudStatus.needsLicence;
    return CloudStatus.ready;
  }

  /// Loads the saved session and device identity. Safe to call offline.
  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return; // storage unavailable: run without cloud persistence
    }
    final p = _prefs!;
    deviceId = p.getString(_kDeviceId) ?? '';
    if (deviceId.isEmpty) {
      deviceId = _randomId(20);
      await p.setString(_kDeviceId, deviceId);
    }
    licenceKey = p.getString(_kLicence);
    deviceName = p.getString(_kDeviceName) ?? '';
    final raw = p.getString(_kSession);
    if (enabled && raw != null) {
      try {
        _rest.session = AuthSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        _rest.session = null;
      }
    }
    notifyListeners();
    if (signedIn) unawaited(_refreshProfileQuietly());
  }

  /// Refreshes the profile in the background; ignores network errors.
  Future<void> _refreshProfileQuietly() async {
    try {
      await _loadProfile();
      notifyListeners();
    } catch (_) {}
  }

  // ----------------------------------------------------------------- account

  Future<void> signIn(String email, String password) => _run(() async {
        await _rest.signIn(email, password);
        await _saveSession();
        await _loadProfile(createIfMissing: true);
      });

  Future<void> register(String name, String email, String password, String phone) =>
      _run(() async {
        final s = await _rest.signUp(email, password);
        await _saveSession();
        await _rest.patch('users/${s.uid}', {
          'name': name.trim(),
          'email': s.email,
          'phone': phone.trim(),
          'role': 'operator',
          'dealerUid': null,
          'createdAt': DateTime.now(),
        });
        await _loadProfile();
      });

  Future<void> signOut() async {
    _rest.session = null;
    profile = null;
    licenceKey = null;
    await _prefs?.remove(_kSession);
    await _prefs?.remove(_kLicence);
    notifyListeners();
  }

  /// Deletes this account's cloud data and then the login itself. The licence
  /// record stays, so the key cannot be activated twice.
  Future<void> deleteAccount(String password) => _run(() async {
        final uid = _requireSession().uid;
        await _rest.signIn(_requireSession().email, password); // proves it is the owner
        _deleting = true; // stops live sync from adding records meanwhile
        try {
          for (final c in const ['jobs', 'fields', 'devices']) {
            await _deleteAll(c, () => _rest.whereEquals(c, 'ownerUid', uid));
          }
          final records = 'users/$uid/offlineRecords';
          await _deleteAll(records, () => _rest.list(records));
          await _rest.delete('users/$uid');
          await _rest.deleteLogin();
          deviceName = '';
          await _prefs?.remove(_kDeviceName);
          await signOut();
        } finally {
          _deleting = false;
        }
      });

  Future<void> _deleteAll(String path, Future<List<Doc>> Function() page) async {
    for (var docs = await page(); docs.isNotEmpty; docs = await page()) {
      for (final d in docs) {
        await _rest.delete('$path/${d.id}');
      }
    }
  }

  Future<void> _loadProfile({bool createIfMissing = false}) async {
    final s = _rest.session;
    if (s == null) return;
    var doc = await _rest.getDoc('users/${s.uid}');
    if (doc == null && createIfMissing) {
      await _rest.patch('users/${s.uid}', {
        'name': s.email.split('@').first,
        'email': s.email,
        'phone': '',
        'role': 'operator',
        'dealerUid': null,
        'createdAt': DateTime.now(),
      });
      doc = await _rest.getDoc('users/${s.uid}');
    }
    if (doc == null) return;
    final dealer = doc.data['dealerUid'];
    profile = CloudProfile(
      name: strOf(doc.data, 'name', s.email),
      email: strOf(doc.data, 'email', s.email),
      role: strOf(doc.data, 'role', 'operator'),
      dealerUid: dealer is String && dealer.isNotEmpty ? dealer : null,
    );
  }

  // ----------------------------------------------------------------- licence

  /// Activates [key] for this tablet and registers the tractor.
  Future<void> activateLicence(String key, String tractorName) => _run(() async {
        final s = _requireSession();
        final k = key.trim().toUpperCase();
        if (k.length < 8) throw CloudException('Enter the full licence key');
        if (tractorName.trim().isEmpty) throw CloudException('Enter a tractor name');
        await _loadProfile(createIfMissing: true);

        final lic = await _rest.getDoc('licences/$k');
        if (lic == null) throw CloudException('Licence key not found');
        final st = strOf(lic.data, 'status');
        final usedBy = strOf(lic.data, 'deviceId');
        if (st == 'revoked') throw CloudException('This licence has been revoked');
        if (st == 'active' && usedBy != deviceId) {
          throw CloudException('Key already used on another tablet — ask your dealer to reset it');
        }
        if (st == 'unused') {
          await _rest.patch('licences/$k', {
            'status': 'active',
            'deviceId': deviceId,
            'activatedBy': s.uid,
            'activatedAt': DateTime.now(),
          }, mask: const ['status', 'deviceId', 'activatedBy', 'activatedAt']);
        }

        await _rest.patch('devices/$deviceId', {
          'name': tractorName.trim(),
          'licenceKey': k,
          'ownerUid': s.uid,
          'dealerUid': profile?.dealerUid,
          'appVersion': appVersion,
          'lastSeen': DateTime.now(),
          'state': 'idle',
          'progress': 0.0,
          'jobId': null,
        });

        licenceKey = k;
        deviceName = tractorName.trim();
        await _prefs?.setString(_kLicence, k);
        await _prefs?.setString(_kDeviceName, deviceName);
      });

  // ------------------------------------------------------------------ fields

  Future<List<CloudField>> listFields() async {
    final s = _requireSession();
    final docs = await _rest.whereEquals('fields', 'ownerUid', s.uid);
    final out = <CloudField>[];
    for (final d in docs) {
      final c = FieldConfig(
        length: numOf(d.data, 'length'),
        width: numOf(d.data, 'width'),
        implementWidth: numOf(d.data, 'implementWidth'),
        headland: numOf(d.data, 'headland'),
        overlapPercent: numOf(d.data, 'overlapPercent'),
        minTurnRadius: numOf(d.data, 'minTurnRadius'),
      );
      if (c.validate().isEmpty) out.add(CloudField(d.id, strOf(d.data, 'name', 'Field'), c));
    }
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }

  Future<void> saveField(String name, FieldConfig c) => _run(() async {
        final s = _requireSession();
        if (profile == null) await _loadProfile(createIfMissing: true);
        final now = DateTime.now();
        await _rest.create('fields', {
          'name': name.trim().isEmpty ? 'Field' : name.trim(),
          ...fieldMap(c),
          'ownerUid': s.uid,
          'dealerUid': profile?.dealerUid,
          'createdAt': now,
          'updatedAt': now,
        });
      });

  static Map<String, Object?> fieldMap(FieldConfig c) => {
        'length': c.length,
        'width': c.width,
        'implementWidth': c.implementWidth,
        'headland': c.headland,
        'overlapPercent': c.overlapPercent,
        'minTurnRadius': c.minTurnRadius,
      };

  // --------------------------------------------------------- jobs/telemetry

  bool get canSync => status == CloudStatus.ready && !_deleting;

  Future<String?> createJob(Map<String, Object?> job) async {
    final s = _rest.session;
    if (!canSync || s == null) return null;
    return _quiet(() => _rest.create('jobs', {
          ...job,
          'ownerUid': s.uid,
          'dealerUid': profile?.dealerUid,
          'deviceId': deviceId,
        }));
  }

  Future<void> updateJob(String jobId, Map<String, Object?> fields) async {
    if (!canSync) return;
    await _quiet(() => _rest.patch('jobs/$jobId', fields, mask: fields.keys.toList()));
  }

  Future<void> pushTelemetry(Map<String, Object?> fields) async {
    if (!canSync) return;
    final ok = await _quiet(() async {
      await _rest.patch('devices/$deviceId', fields, mask: fields.keys.toList());
      return true;
    });
    if (ok == true) {
      lastSync = DateTime.now();
      notifyListeners();
    }
  }

  /// Upload only explicitly queued diagnostic records for the current account.
  Future<void> uploadOfflineRecord(String uid, String id, String payload, String createdAt) async {
    if (!enabled || _requireSession().uid != uid) {
      throw CloudException('Account changed or cloud disabled');
    }
    await _rest.patch('users/$uid/offlineRecords/$id', {
      'payload': payload, 'createdAt': createdAt, 'kind': 'gps_logs',
    });
  }

  // ---------------------------------------------------------------- helpers

  AuthSession _requireSession() {
    final s = _rest.session;
    if (s == null) throw CloudException('Sign in first');
    return s;
  }

  Future<void> _saveSession() async {
    final s = _rest.session;
    if (s != null) await _prefs?.setString(_kSession, jsonEncode(s.toJson()));
  }

  /// Runs a user-initiated action: sets [busy], records [lastError], rethrows.
  Future<void> _run(Future<void> Function() action) async {
    busy = true;
    lastError = null;
    notifyListeners();
    try {
      await action();
      await _saveSession();
    } on CloudException catch (e) {
      lastError = e.message;
      if (e.message.startsWith('Session expired')) await signOut();
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Background sync: never throws, remembers the last error.
  Future<T?> _quiet<T>(Future<T> Function() action) async {
    try {
      final r = await action();
      await _saveSession();
      if (lastError != null) {
        lastError = null;
        notifyListeners();
      }
      return r;
    } catch (e) {
      final msg = e.toString();
      if (lastError != msg) {
        lastError = msg;
        notifyListeners();
      }
      return null;
    }
  }

  static String _randomId(int length) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final r = math.Random.secure();
    return List.generate(length, (_) => chars[r.nextInt(chars.length)]).join();
  }
}

/// App-wide instance.
final CloudService cloud = CloudService();
