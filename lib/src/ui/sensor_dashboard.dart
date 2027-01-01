import '../field_validation.dart';
import '../ultra_readiness.dart';
import '../settings.dart';
import 'strings.dart';
import 'dart:async';
import 'package:sensors_plus/sensors_plus.dart';
import '../app_info.dart';
import '../gnss/mapping_validation.dart';
import '../gnss/field_geometry.dart';
import '../gnss/precision_diagnostics.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:convert';
import 'dart:math';
import 'hardware_diagnostics.dart';
import 'field_review_card.dart';
import '../gnss/field_review.dart';
import '../gnss/diagnostic_csv.dart';
import 'package:flutter/services.dart';
import '../gnss/nmea_stream.dart';
import '../cloud/cloud_service.dart';
import '../gnss/nmea_parser.dart';
import '../gnss/diagnostic_integrity.dart';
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
  StreamSubscription<AccelerometerEvent>? _phoneAccel;
  StreamSubscription<GyroscopeEvent>? _phoneGyro;
  String _accelText = 'OFFLINE', _gyroText = 'OFFLINE';
  void _startImu() {
    if (_phoneAccel != null || _phoneGyro != null) return;
    _phoneAccel = accelerometerEventStream(samplingPeriod: const Duration(milliseconds: 250)).listen((e) {
      if (mounted) setState(() => _accelText = !FieldValidation.validVector(e.x, e.y, e.z) ? 'Invalid sample' : '${e.x.toStringAsFixed(2)}, ${e.y.toStringAsFixed(2)}, ${e.z.toStringAsFixed(2)} m/s²');
    }, onError: (Object e) { if (mounted) setState(() => _accelText = 'Unavailable'); });
    _phoneGyro = gyroscopeEventStream(samplingPeriod: const Duration(milliseconds: 250)).listen((e) {
      if (mounted) setState(() => _gyroText = !FieldValidation.validVector(e.x, e.y, e.z) ? 'Invalid sample' : '${e.x.toStringAsFixed(2)}, ${e.y.toStringAsFixed(2)}, ${e.z.toStringAsFixed(2)} rad/s');
    }, onError: (Object e) { if (mounted) setState(() => _gyroText = 'Unavailable'); });
  }
  void _stopImu() {
    unawaited(_phoneAccel?.cancel()); unawaited(_phoneGyro?.cancel());
    _phoneAccel = null; _phoneGyro = null;
    _accelText = 'OFFLINE'; _gyroText = 'OFFLINE';
  }
  Position? _position;
  String _status = 'OFFLINE';
  bool _starting = false;
  DateTime? _requestedAt;
  FieldReview _review = FieldReview(const []);
  bool _dirty = false;
  bool _opening = false;
  bool _confirming = false;

  GeoPoint? get _fix {
    final p = _position;
    if (p == null) return null;
    return {'latitude': p.latitude, 'longitude': p.longitude, 'accuracy': p.accuracy};
  }

  void _capture() {
    final p = _position;
    final fix = _fix;
    if (p == null || fix == null || _saving || _opening) return;
    // Recheck the current timestamp at tap time, including between timer ticks.
    final next = _review.capture(fix, DateTime.now().difference(p.timestamp));
    if (!identical(next, _review)) {
      setState(() {
        _review = next;
        _dirty = true;
      });
    }
  }

  Future<bool> _canReplace() async {
    if (!_dirty) return true;
    if (_confirming || _saving || !mounted) return false;
    _confirming = true;
    try {
      return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Discard unsaved boundary changes?')),
          content: Text(tr('Saved fields will stay on this device.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false),
                child: Text(tr('Cancel'))),
            TextButton(onPressed: () => Navigator.pop(ctx, true),
                child: Text(tr('Discard changes'))),
          ],
        ),
      ) ?? false;
    } finally {
      _confirming = false;
    }
  }

  Future<void> _resetBoundary() async {
    if (!await _canReplace() || !mounted) return;
    setState(() {
      _review = FieldReview(const []);
      _dirty = false;
    });
  }

  Future<void> _saveBoundary() async {
    if (!_dirty || _saving || _opening || _review.error != null) return;
    final snapshot = _review;
    setState(() => _saving = true);
    try {
      await _store.save('fields', jsonEncode({
        'source': 'phone_boundary_preview',
        'points': snapshot.points,
      }));
      if (!mounted) return;
      if (identical(snapshot, _review)) setState(() => _dirty = false);
      _notice('Saved on device');
    } catch (_) {
      if (mounted) _notice('Could not save boundary');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _notice(String key) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(tr(key))));
  }

  final _track = <GeoPoint>[];
  bool _recording = false;
  String _trackReason = 'Waiting for recording';
  int _rejected = 0;
  int _stationaryRejected = 0;
  Future<void> _openField() async {
    if (_opening || _saving) return;
    setState(() => _opening = true);
    try {
      int? before;
      String? payload;
      while (mounted) {
        final rows = await _store.fieldPage(beforeId: before);
        if (!mounted) return;
        final selected = await showDialog<int>(context: context, builder: (ctx) => SimpleDialog(
          title: Text(_label('Saved fields', 'सेव किए खेत', 'जतन केलेली शेते')),
          children: [
            if (rows.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(_label('No more fields', 'और खेत नहीं', 'आणखी शेते नाहीत'))),
            for (var i = 0; i < rows.length; i++)
              SimpleDialogOption(onPressed: () => Navigator.pop(ctx, i),
                child: Text('Field ${rows[i]['id']} • ${rows[i]['created_at']}')),
            if (rows.length == 25) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, -1),
                child: Text(_label('Older fields', 'पुराने खेत', 'जुनी शेते'))),
          ],
        ));
        if (selected == null || !mounted) return;
        if (selected == -1) {
          before = rows.last['id'] as int;
          continue;
        }
        payload = rows[selected]['payload'] as String;
        break;
      }
      if (payload == null || !mounted) return;
      final points = readStoredBoundary(payload);
      if (points == null) throw StateError('Invalid boundary');
      if (!await _canReplace() || !mounted) return;
      setState(() {
        _review = FieldReview(points);
        _dirty = false;
      });
      _notice('Field reopened');
    } catch (_) {
      if (mounted) _notice('Field unavailable');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }
  int _generation = 0;
  final _nmea = TextEditingController();
  final _store = OfflineStore();
  Map<String, String>? _decoded;
  String _message = '';
  bool _saving = false;
  static const _receiver = MethodChannel('robotrac/gnss_read');
  NmeaStream _stream = NmeaStream();
  String _receiverStatus = 'OFFLINE';
  bool _polling = false;
  String get _language => settings.lang.name;
  String _label(String en, String hi, String mr) => _language == 'hi' ? hi : _language == 'mr' ? mr : en;
  bool _receiverActive = false;
  bool _receiverConnecting = false;
  int _receiverEpoch = 0;

  Future<void> _chooseReceiver() async {
    if (_receiverConnecting) return;
    setState(() => _receiverConnecting = true);
    final stopping = _stopReceiver();
    final epoch = _receiverEpoch;
    try {
      await stopping;
      if (!mounted || epoch != _receiverEpoch) return;
      final devices = await _receiver.invokeListMethod<dynamic>('devices') ?? [];
      if (!mounted || epoch != _receiverEpoch) return;
      final id = await showDialog<String>(context: context, builder: (context) => SimpleDialog(
        title: const Text('Paired Bluetooth SPP / USB receiver'),
        children: [
          for (final d in devices) SimpleDialogOption(
            onPressed: () => Navigator.pop(context, d['id'] as String),
            child: Text(d['name'].toString())),
          if (devices.isEmpty) const Padding(padding: EdgeInsets.all(16),
            child: Text('No devices. Pair Bluetooth or attach USB first.')),
        ],
      ));
      if (id == null || !mounted || epoch != _receiverEpoch) return;
      _stream = NmeaStream();
      final message = await _receiver.invokeMethod<String>('connect', {'id': id});
      if (!mounted || epoch != _receiverEpoch) {
        await _receiver.invokeMethod<void>('stop');
        return;
      }
      setState(() { _receiverActive = true; _receiverStatus = message ?? 'CONNECTING'; });
    } catch (_) {
      if (mounted && epoch == _receiverEpoch) setState(() => _receiverStatus = 'Receiver unavailable');
    } finally {
      if (mounted) setState(() => _receiverConnecting = false);
    }
  }

  Future<void> _pollReceiver() async {
    if (!_receiverActive || _polling) return;
    _polling = true;
    final epoch = _receiverEpoch;
    try {
      final result = await _receiver.invokeMapMethod<String, dynamic>('poll');
      if (!mounted || !_receiverActive || epoch != _receiverEpoch || result == null) return;
      setState(() {
        _receiverStatus = result['status'].toString();
        final bytes = (result['bytes'] as List).cast<int>();
        if (FieldValidation.validReceiverBytes(bytes)) {
          _stream.add(bytes);
        } else {
          _receiverStatus = 'Invalid receiver packet';
        }
      });
    } catch (_) {
      if (mounted && epoch == _receiverEpoch) setState(() => _receiverStatus = 'Receiver error');
    } finally { _polling = false; }
  }

  Future<void> _stopReceiver() async {
    ++_receiverEpoch;
    _receiverActive = false;
    try { await _receiver.invokeMethod<void>('stop'); } catch (_) {}
    if (mounted) setState(() { _receiverStatus = 'OFFLINE'; _stream = NmeaStream(); });
  }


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
        if (!FieldValidation.canSync(uid, cloud.session?.uid, cloud.enabled)) throw StateError('Account changed');
        final id = row['record_id'] as String;
        await cloud.uploadOfflineRecord(uid, id, row['payload'] as String,
          row['created_at'] as String).timeout(const Duration(seconds: 30));
        if (!FieldValidation.canSync(uid, cloud.session?.uid, cloud.enabled)) throw StateError('Account changed during upload');
        await _store.acknowledge(id, uid);
      }
      if (mounted) setState(() => _message = 'Uploaded ${rows.length} queued records');
    } catch (_) {
      if (mounted) setState(() => _message = 'Sync paused; unsent records retained');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _queueSample([Map<String, String>? receiverSample, String source = 'manual_nmea']) async {
    final uid = cloud.session?.uid;
    final sample = receiverSample ?? _decoded;
    if (_saving || uid == null || sample == null || !cloud.enabled) return;
    setState(() => _saving = true);
    try {
      final random = Random.secure();
      final id = List.generate(32, (_) => random.nextInt(16).toRadixString(16)).join();
      await _store.enqueue(id, uid, jsonEncode({'source': source, ...sample}));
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
      unawaited(_pollReceiver());
    });
  }

  Future<void> _start() async {
    if (_starting || _subscription != null) return;
    final generation = ++_generation;
    setState(() { _starting = true; _requestedAt = DateTime.now(); _status = 'CHECKING'; });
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
        setState(() {
          _position = position; _status = 'PHONE GPS';
          final point=<String,double>{'latitude':position.latitude,'longitude':position.longitude,'accuracy':position.accuracy};
          if (_recording && _track.length < 2000) {
            final reason = gpsRejection(point, position.accuracy, DateTime.now().difference(position.timestamp));
            if (reason != null) { _trackReason = reason; _rejected++; }
            else if (_track.isNotEmpty && position.speed.isFinite && position.speed >= 0 && position.speed < 0.2) { _trackReason = 'Stationary speed — possible GPS drift'; _rejected++; _stationaryRejected++; }
            else if (_track.isNotEmpty && trackLength([_track.last,point]) < 2) { _trackReason = 'Movement below 2 m'; _rejected++; }
            else { _track.add(point); _trackReason = 'Point accepted'; }
          }
          if(_track.length>=2000)_recording=false;
        });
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
    if (mounted) {
      setState(() {
        _recording = false; _position = null; _starting = false; _status = status;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) { _stopImu(); _stop(); unawaited(_stopReceiver()); }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ++_generation;
    _clock?.cancel();
    _stopImu();
    _receiverActive = false;
    ++_receiverEpoch;
    unawaited(_receiver.invokeMethod<void>('stop').catchError((Object _) {}));
    _nmea.dispose();
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = _position;
    final receiverRecent = receiverQuality(_stream.receivedAt, DateTime.now(),
        connected: _receiverActive) == SampleQuality.recent;
    final fresh = p != null &&
        FieldValidation.freshTelemetry(DateTime.now().difference(p.timestamp), limit: const Duration(seconds: 10)) &&
        FieldValidation.validPosition(p.latitude, p.longitude) &&
        FieldValidation.acceptableAccuracy(p.accuracy, limit: 1000);
    return PopScope<void>(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_dirty || _opening || _saving) return;
        if (await _canReplace() && mounted && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
      appBar: AppBar(title: Text('V$appVersionShort • ${_label("Sensor dashboard", "सेंसर डैशबोर्ड", "सेन्सर डॅशबोर्ड")}'), actions: [PopupMenuButton<String>(onSelected: (v) async { await settings.setLang(AppLang.values.firstWhere((l) => l.name == v)); if (mounted) setState(() {}); }, itemBuilder: (_) => const [PopupMenuItem(value: 'en', child: Text('English')), PopupMenuItem(value: 'hi', child: Text('हिंदी')), PopupMenuItem(value: 'mr', child: Text('मराठी'))])]),
      body: SafeArea(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(_label('READ ONLY — STEERING OUTPUT DISABLED', 'केवल निरीक्षण — स्टीयरिंग बंद', 'फक्त निरीक्षण — स्टीयरिंग बंद'),
            style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
          Card(child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
            const Icon(Icons.shield_outlined, color: Colors.greenAccent, size: 32),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_label('ULTRA PRO diagnostics', 'अल्ट्रा प्रो निदान', 'अल्ट्रा प्रो निदान'),
                  style: Theme.of(context).textTheme.titleLarge),
              Text(_label('No actuator output • local records retained', 'कोई नियंत्रण आउटपुट नहीं • स्थानीय रिकॉर्ड सुरक्षित', 'नियंत्रण आउटपुट नाही • स्थानिक नोंदी कायम')),
              Text(_label('Receiver: ', 'रिसीवर: ', 'रिसीव्हर: ') +
                  (receiverRecent ? _label('Recent data', 'हाल का डेटा', 'अलीकडील डेटा') : _label('No recent data', 'ताजा डेटा नहीं', 'अलीकडील डेटा नाही'))),
            ])),
          ]))),
          ListTile(title: Text(_label('Phone GPS', 'फोन जीपीएस', 'फोन जीपीएस')),
            subtitle: Text(p != null && !fresh ? 'STALE FIX' : _status)),
          Wrap(spacing: 12, children: [
            FilledButton(onPressed: _starting || _subscription != null ? null : _start,
              child: Text(_label('Start GPS', 'जीपीएस शुरू करें', 'जीपीएस सुरू करा'))),
            OutlinedButton(onPressed: () => _stop(), child: Text(_label('Stop GPS', 'जीपीएस बंद करें', 'जीपीएस बंद करा'))),
          ]),
          if (_requestedAt != null && _subscription != null && p == null)
            Text('GPS acquisition / GPS सिग्नल प्रतीक्षा: ${DateTime.now().difference(_requestedAt!).inSeconds} s'),
          if (p != null)
            Text('Fix age / सिग्नल वय: ${DateTime.now().difference(p.timestamp).inSeconds} s'),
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
          if (p != null && fresh) Text(FieldValidation.acceptableAccuracy(p.accuracy) ? 'Diagnostic accuracy threshold met (2 m)' : 'Diagnostic accuracy threshold not met (2 m)'),
          if(p!=null && fresh) Text('Accuracy quality / अचूकता: ${accuracyLabel(p.accuracy)}'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              SizedBox(
                height: 200,
                width: double.infinity,
                child: CustomPaint(painter: _LocalMap(
                  _review.points, List.of(_track), fresh ? _fix : null,
                  _review.error == null,
                )),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(spacing: 14, runSpacing: 6, children: [
                  Text(tr('Boundary'), style: const TextStyle(color: Colors.amber)),
                  Text(tr('Track'), style: const TextStyle(color: Colors.lightGreen)),
                  Text(tr('GPS position'), style: const TextStyle(color: Colors.cyan)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Text(tr('Local sketch only. Do not use for navigation.')),
              ),
            ]),
          ),
          FieldReviewCard(
            review: _review,
            captureIssue: _review.captureIssue(_fix,
                p == null ? null : DateTime.now().difference(p.timestamp)),
            busy: _saving || _opening,
            dirty: _dirty,
            onCapture: _capture,
            onSave: _saveBoundary,
            onUndo: () => setState(() {
              _review = _review.undo();
              _dirty = _review.points.isNotEmpty;
            }),
            onOpen: _openField,
            onReset: _resetBoundary,
          ),
          Text('Track / मार्ग: ${_track.length} points • ${trackLength(_track).toStringAsFixed(1)} m'),
          Text('Recording diagnostics / नोंद तपासणी: $_trackReason • rejected: $_rejected'),
          Text('Stationary drift rejections: $_stationaryRejected'),
          Wrap(spacing:8,children:[
            OutlinedButton(onPressed:_subscription==null || _recording || _track.length>=2000 ? null : ()=>setState(()=>_recording=true),child:const Text('Record track / मार्ग नोंद')),
            OutlinedButton(onPressed:!_recording?null:()=>setState(()=>_recording=false),child:Text(tr('Stop recording'))),
            OutlinedButton(onPressed:_recording || _track.isEmpty?null:()=>setState((){_track.clear();_rejected=0;_stationaryRejected=0;_trackReason='Track cleared';}),child:Text(tr('Clear track'))),
            OutlinedButton(onPressed:_saving || _recording || _track.isEmpty?null:()=>_save({'source':'phone_track','points':_track}),child:Text(tr('Save track locally'))),
          ]),
          const Divider(),
          OutlinedButton(onPressed: _receiverConnecting ? null : () async {
            await _stopReceiver();
            if (!context.mounted) return;
            await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const HardwareDiagnostics()));
          }, child: const Text('BLE / USB serial / phone IMU diagnostics')),
          Text('External GNSS: $_receiverStatus'),
          Text('${tr('Receiver-reported fix')}: ${tr(diagnoseFix(_stream.latest, _stream.receivedAt, DateTime.now(), connected: _receiverActive).name)}'),
          Text(tr('Diagnostic only — not independently verified RTK')),
          Wrap(spacing: 8, children: [
            OutlinedButton(onPressed: () async {
              try { await _receiver.invokeMethod<void>('permission'); } catch (_) {}
            }, child: Text(tr('Bluetooth permission'))),
            OutlinedButton(onPressed: _receiverConnecting ? null : _chooseReceiver, child: Text(tr('Choose receiver'))),
            OutlinedButton(onPressed: _stopReceiver, child: Text(tr('Disconnect'))),
          ]),
          Text('Accepted: ${_stream.accepted} / Rejected: ${_stream.rejected}'),
          if (_stream.receivedAt != null) ...[
            Text(!FieldValidation.freshTelemetry(DateTime.now().difference(_stream.receivedAt!), limit: const Duration(seconds: 10))
              ? 'STALE RECEIVER DATA' : 'Recent receiver sentence (not validated RTK fix)'),
            for (final e in _stream.latest!.entries) Text('${e.key}: ${e.value}'),
            OutlinedButton(onPressed: _saving || !receiverRecent ? null : () => _save({
              'source': 'external_receiver', ..._stream.latest!,
            }), child: Text(tr('Save receiver sample locally'))),
            if (cloud.enabled && cloud.signedIn)
              OutlinedButton(onPressed: _saving || !receiverRecent ? null : () => _queueSample(_stream.latest, 'external_receiver'),
                child: const Text('Queue receiver sample for cloud')),
          ],
          const Divider(),
          const Text('NMEA diagnostic input — manual sample, not live receiver'),
          TextField(controller: _nmea, maxLength: 256,
            decoration: const InputDecoration(labelText: 'Paste one NMEA sentence'),
            onChanged: (_) => setState(() => _decoded = null)),
          OutlinedButton(onPressed: () => setState(() {
            _decoded = NmeaParser.parse(_nmea.text);
            _message = _decoded == null ? 'Invalid or unsupported sentence' : 'Checksum accepted; sample only';
          }), child: Text(tr('Decode NMEA'))),
          if (_decoded != null) ...[
            Text('Decimal latitude: ${decimalCoordinate(_decoded!['latitudeRaw'],_decoded!['ns'],latitude:true) ?? 'Unavailable'}'),
            Text('Decimal longitude: ${decimalCoordinate(_decoded!['longitudeRaw'],_decoded!['ew'],latitude:false) ?? 'Unavailable'}'),
            Text('Sample fix: ${fixLabel(_decoded!['fixQuality'])}'),
            for (final e in _decoded!.entries) Text('${e.key}: ${e.value}'),
            OutlinedButton(onPressed: _saving ? null : () => _save({
              'source':'manual_nmea', ..._decoded!,
            }), child: Text(tr('Save sample locally'))),
          ],
          OutlinedButton(onPressed: _saving ? null : () async {
            try {
              final rows = await _store.list('gps_logs');
              await Clipboard.setData(ClipboardData(text: diagnosticCsv(rows)));
              if (mounted) setState(() => _message = 'Latest local records copied as CSV');
            } catch (_) {
              if (mounted) setState(() => _message = 'CSV export failed');
            }
          }, child: const Text('Copy local CSV (contains location data)')),
          OutlinedButton(onPressed: _saving ? null : () async {
            try {
              final rows = await _store.list('gps_logs');
              final path = await FilePicker.platform.saveFile(dialogTitle:'Export location records',fileName:'robotrac-diagnostics.csv',bytes:Uint8List.fromList(utf8.encode(diagnosticCsv(rows))));
              if(mounted) setState(()=>_message=path == null ? 'Export cancelled' : 'CSV exported');
            } catch (_) { if(mounted) setState(()=>_message='CSV export failed'); }
          }, child: const Text('Export CSV file (location data)')),
          OutlinedButton(onPressed: _history, child: Text(tr('View local history'))),
          if (cloud.enabled && cloud.signedIn) ...[
            OutlinedButton(onPressed: _saving || _decoded == null ? null : () => _queueSample(),
              child: const Text('Queue decoded sample for cloud')),
            OutlinedButton(onPressed: _saving ? null : _sync,
              child: Text(_label('Sync my queued samples', 'रिकॉर्ड सिंक करें', 'नोंदी सिंक करा'))),
          ],
          Text(_message),
          const Divider(),
          const ListTile(title:Text('Phone IMU / फोन सेन्सर'),subtitle:Text('Read-only, not calibrated tractor IMU')),
          OutlinedButton(onPressed: _startImu, child: Text(tr('Start phone IMU'))),
          OutlinedButton(onPressed: () => setState(_stopImu), child: Text(tr('Stop phone IMU'))),
          Text('Accelerometer XYZ: $_accelText'),
          Text('Gyroscope XYZ: $_gyroText'),
          Text('Firebase configuration: ${cloud.enabled ? "Configured" : "Not configured"}'),
          Text('Cloud session: ${cloud.signedIn ? "Signed in" : "Signed out"}'),
          for (final name in ['External tractor IMU', 'Steering angle', 'ECU'])
            ListTile(title: Text(name), subtitle: const Text('OFFLINE — interface not integrated')),
          const Text('Phone location is not RTK guidance. Records are saved locally only when you tap Save. Cloud upload requires sign-in and explicit queue and sync actions.'),
        ],
      )),
    ));
  }
}

class _LocalMap extends CustomPainter {
 final List<GeoPoint> boundary,track;
 final GeoPoint? current;
 final bool validBoundary;
 _LocalMap(this.boundary,this.track,this.current,this.validBoundary);
 @override
 void paint(Canvas canvas,Size size){
 final all=localPoints([...boundary,...track,if(current!=null)current!]);
 if(all.isEmpty || size.width<20 || size.height<20)return;
 final xs=all.map((p)=>p[0]),ys=all.map((p)=>p[1]);
 final minX=xs.reduce(min),maxX=xs.reduce(max),minY=ys.reduce(min),maxY=ys.reduce(max);
 final a=current?['accuracy'] ?? 0.0;
 final radius=a.isFinite && a>0 ? a : 0.0;
 final spanX=max(20.0,maxX-minX+2*radius);
 final spanY=max(20.0,maxY-minY+2*radius);
 final scale=min((size.width-20)/spanX,(size.height-20)/spanY);
 Offset point(int i)=>Offset(size.width/2+(all[i][0]-(minX+maxX)/2)*scale,size.height/2-(all[i][1]-(minY+maxY)/2)*scale);
 void line(int start,int count,Color color,bool close){
 if(count==0)return;
 final path=Path()..moveTo(point(start).dx,point(start).dy);
 for(int i=start+1;i<start+count;i++){path.lineTo(point(i).dx,point(i).dy);}
 if(close && count>=3) {
   path.close();
   if (validBoundary) {
     canvas.drawPath(path, Paint()..color = color.withAlpha(28));
   }
 }
 canvas.drawPath(path,Paint()..color=color..style=PaintingStyle.stroke..strokeWidth=2);
 }
 line(0,boundary.length,Colors.amber,true);
 line(boundary.length,track.length,Colors.lightGreen,false);
 for (var i = 0; i < boundary.length; i++) {
   canvas.drawCircle(point(i), i == 0 ? 5 : 3, Paint()..color = Colors.amber);
 }
 if(current!=null){
 final accuracy=current!['accuracy'];
 if(accuracy!=null && accuracy.isFinite && accuracy>0){
 canvas.drawCircle(point(all.length-1),accuracy*scale,Paint()..color=Colors.cyan.withAlpha(45));
 }
 canvas.drawCircle(point(all.length-1),5,Paint()..color=Colors.cyan);
 }
 final ruler= min(80.0,size.width-20);
 canvas.drawLine(Offset(10,size.height-5),Offset(10+ruler,size.height-5),Paint()..color=Colors.white70..strokeWidth=2);
 final label=TextPainter(text:TextSpan(text:'${(ruler/scale).toStringAsFixed(1)} m',style:const TextStyle(color:Colors.white70,fontSize:11)),textDirection:TextDirection.ltr)..layout();
 label.paint(canvas,Offset(10,size.height-20));
 }
 @override
 bool shouldRepaint(covariant _LocalMap oldDelegate)=>true;
}
