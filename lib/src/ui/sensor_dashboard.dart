import 'dart:async';
import 'dart:convert';
import 'dart:math';
import '../cloud/cloud_service.dart';
import '../gnss/nmea_parser.dart';
import '../storage/offline_store.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

/// Read-only phone location. Never feeds the simulation or steering.
class SensorDashboard extends StatefulWidget {
  const SensorDashboard({super.key});
  @override
  State<SensorDashboard> createState() => _SensorDashboardState();
}

class _SensorDashboardState extends State<SensorDashboard>
    with WidgetsBindingObserver {
  StreamSubscription<Position>? _subscription;
  Timer? _clock;
  Position? _position;
  String _status = 'OFFLINE';
  bool _starting = false;
  int _generation = 0;
  final _nmea = TextEditingController();
  final _store = OfflineStore();
  Map<String, String>? _decoded;
  String _message = '';
  bool _saving = false;

  Future<void> _save(Map<String, Object?> data) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _store.save('gps_logs', jsonEncode(data));
      if (mounted) setState(() => _message = 'Saved locally');
    } catch (_) {
      if (mounted) setState(() => _message = 'Local save failed');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _sync() async {
    final uid = cloud.session?.uid;
    if (_saving || uid == null || !cloud.enabled) return;
    setState(() => _saving = true);
    try {
      final rows = await _store.pending(uid);
      for (final row in rows) {
        final id = row['record_id'] as String;
        await cloud.uploadOfflineRecord(uid, id, row['payload'] as String,
          row['created_at'] as String);
        await _store.acknowledge(id, uid);
      }
      if (mounted) setState(() => _message = 'Uploaded ${rows.length} queued records');
    } catch (_) {
      if (mounted) setState(() => _message = 'Sync paused; unsent records retained');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _queueSample() async {
    final uid = cloud.session?.uid;
    final sample = _decoded;
    if (_saving || uid == null || sample == null || !cloud.enabled) return;
    setState(() => _saving = true);
    try {
      final random = Random.secure();
      final id = List.generate(32, (_) => random.nextInt(16).toRadixString(16)).join();
      await _store.enqueue(id, uid, jsonEncode({'source': 'manual_nmea', ...sample}));
      if (mounted) setState(() => _message = 'Queued for explicit cloud sync');
    } catch (_) {
      if (mounted) setState(() => _message = 'Queue failed');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _history() async {
    try {
      final rows = await _store.list('gps_logs');
      if (!mounted) return;
      await showDialog<void>(context: context, builder: (context) => AlertDialog(
        title: const Text('Local records (latest 100)'),
        content: SizedBox(width: 500, child: ListView(shrinkWrap: true,
          children: rows.map((r) => ListTile(title: Text(r['created_at'].toString()),
            subtitle: Text(r['payload'].toString()))).toList())),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      ));
    } catch (_) {
      if (mounted) setState(() => _message = 'History unavailable');
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _start() async {
    if (_starting || _subscription != null) return;
    final generation = ++_generation;
    setState(() { _starting = true; _status = 'CHECKING'; });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Enable phone location services');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        throw StateError('Location permission denied; check device settings');
      }
      if (!mounted || generation != _generation) return;
      setState(() => _status = 'WAITING FOR FIX');
      _subscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high, distanceFilter: 0),
      ).listen((position) {
        if (!mounted || generation != _generation) return;
        setState(() { _position = position; _status = 'PHONE GPS'; });
      }, onError: (Object error) {
        if (mounted && generation == _generation) _stop('GPS ERROR');
      }, onDone: () {
        if (mounted && generation == _generation) _stop('OFFLINE');
      });
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(() => _status = error.toString());
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _starting = false);
      }
    }
  }

  void _stop([String status = 'OFFLINE']) {
    ++_generation;
    unawaited(_subscription?.cancel());
    _subscription = null;
    if (mounted) setState(() {
      _position = null; _starting = false; _status = status;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) _stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ++_generation;
    _clock?.cancel();
    _nmea.dispose();
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = _position;
    final fresh = p != null &&
        DateTime.now().difference(p.timestamp).abs() <= const Duration(seconds: 10);
    return Scaffold(
      appBar: AppBar(title: const Text('V10.3 • Sensor dashboard')),
      body: SafeArea(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('READ ONLY — STEERING OUTPUT DISABLED',
            style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
          ListTile(title: const Text('Phone GPS'),
            subtitle: Text(p != null && !fresh ? 'STALE FIX' : _status)),
          Wrap(spacing: 12, children: [
            FilledButton(onPressed: _starting || _subscription != null ? null : _start,
              child: const Text('Start GPS')),
            OutlinedButton(onPressed: () => _stop(), child: const Text('Stop GPS')),
          ]),
          if (p != null && fresh) ...[
            Text('Latitude: ${p.latitude.toStringAsFixed(6)}'),
            Text('Longitude: ${p.longitude.toStringAsFixed(6)}'),
            Text('Accuracy: ${p.accuracy.toStringAsFixed(1)} m'),
            Text('Speed: ${(p.speed * 3.6).toStringAsFixed(1)} km/h'),
            Text('Heading: ${p.heading.toStringAsFixed(1)}°'),
            Text('Fix time: ${p.timestamp.toLocal()}'),
          ],
          if (p != null && fresh)
            OutlinedButton(onPressed: _saving ? null : () => _save({
              'source':'phone', 'latitude':p.latitude, 'longitude':p.longitude,
              'accuracy':p.accuracy, 'fixTime':p.timestamp.toIso8601String(),
            }), child: const Text('Save current GPS fix locally')),
          const Divider(),
          const Text('NMEA diagnostic input — manual sample, not live receiver'),
          TextField(controller: _nmea, maxLength: 256,
            decoration: const InputDecoration(labelText: 'Paste one NMEA sentence'),
            onChanged: (_) => setState(() => _decoded = null)),
          OutlinedButton(onPressed: () => setState(() {
            _decoded = NmeaParser.parse(_nmea.text);
            _message = _decoded == null ? 'Invalid or unsupported sentence' : 'Checksum accepted; sample only';
          }), child: const Text('Decode NMEA')),
          if (_decoded != null) ...[
            for (final e in _decoded!.entries) Text('${e.key}: ${e.value}'),
            OutlinedButton(onPressed: _saving ? null : () => _save({
              'source':'manual_nmea', ..._decoded!,
            }), child: const Text('Save sample locally')),
          ],
          OutlinedButton(onPressed: _history, child: const Text('View local history')),
          if (cloud.enabled && cloud.signedIn) ...[
            OutlinedButton(onPressed: _saving || _decoded == null ? null : _queueSample,
              child: const Text('Queue decoded sample for cloud')),
            OutlinedButton(onPressed: _saving ? null : _sync,
              child: const Text('Sync my queued samples')),
          ],
          Text(_message),
          const Divider(),
          for (final name in ['External RTK-GNSS', 'IMU', 'Steering angle', 'ECU'])
            ListTile(title: Text(name), subtitle: const Text('OFFLINE — interface not integrated')),
          const Text('Phone location is not RTK guidance. Records are saved locally only when you tap Save. Cloud upload requires sign-in and explicit queue and sync actions.'),
        ],
      )),
    );
  }
}
