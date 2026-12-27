import 'dart:async';
import '../app_info.dart';
import '../ultra_readiness.dart';
import '../field_validation.dart';
import 'strings.dart';
import '../gnss/precision_diagnostics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:usb_serial/usb_serial.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../gnss/nmea_stream.dart';
import '../gnss/diagnostic_integrity.dart';

/// Diagnostic transport only. No application payload writes.
class HardwareDiagnostics extends StatefulWidget {
  const HardwareDiagnostics({super.key});
  @override
  State<HardwareDiagnostics> createState() => _HardwareDiagnosticsState();
}
class _HardwareDiagnosticsState extends State<HardwareDiagnostics> with WidgetsBindingObserver {
  BluetoothDevice? _ble;
  UsbPort? _usb;
  StreamSubscription<List<int>>? _input;
  StreamSubscription<AccelerometerEvent>? _accel;
  StreamSubscription<GyroscopeEvent>? _gyro;
  NmeaStream _stream = NmeaStream();
  Timer? _refresh;
  String _status = 'OFFLINE';
  String _a = 'OFFLINE', _g = 'OFFLINE';
  final _accHistory = <List<double>>[];
  final _gyroHistory = <List<double>>[];
  List<double>? _reference;
  List<double>? _tilt;
  void _append(List<List<double>> history, List<double> sample) {
    if (!sample.every((v)=>v.isFinite)) return;
    history.add(sample);
    if (history.length > 120) history.removeAt(0);
  }
  bool _busy = false;
  int _epoch = 0;
  int _baud = 9600;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh = Timer.periodic(const Duration(seconds: 1), (_) { if (mounted) setState(() {}); });
  }
  void _receive(List<int> bytes) {
    if (mounted && FieldValidation.validReceiverBytes(bytes)) setState(() => _stream.add(bytes));
  }
  Future<void> _stop() async {
    ++_epoch;
    _stream = NmeaStream();
    _tilt = null; _reference = null;
    _accHistory.clear(); _gyroHistory.clear();
    await _input?.cancel(); _input = null;
    await _accel?.cancel(); _accel = null;
    await _gyro?.cancel(); _gyro = null;
    final b = _ble; _ble = null;
    final u = _usb; _usb = null;
    try { await FlutterBluePlus.stopScan(); } catch (_) {}
    try { await b?.disconnect(); } catch (_) {}
    try { await u?.close(); } catch (_) {}
    if (mounted) setState(() { _status = 'OFFLINE'; _a = 'OFFLINE'; _g = 'OFFLINE'; });
  }
  Future<T?> _pick<T>(String title, List<T> values, String Function(T) label) async {
    if (!mounted) return null;
    return showDialog<T>(context: context, builder: (context) => SimpleDialog(
      title: Text(title), children: [
        for (final v in values) SimpleDialogOption(onPressed: () => Navigator.pop(context,v), child: Text(label(v))),
        if (values.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(tr('No compatible devices found'))),
      ]));
  }
  Future<void> _connect(bool ble) async {
    if (_busy) return;
    setState(() => _busy = true);
    final stopping = _stop();
    final epoch = _epoch;
    try {
      await stopping;
      if (!mounted || epoch != _epoch) return;
      if (ble) {
        await FlutterBluePlus.startScan(timeout: const Duration(seconds: 5));
        await Future<void>.delayed(const Duration(seconds: 5));
        await FlutterBluePlus.stopScan();
        if (!mounted || epoch != _epoch) return;
        final device = await _pick('BLE receiver', FlutterBluePlus.lastScanResults.map((r)=>r.device).toList(), (d)=>'${d.platformName} ${d.remoteId}');
        if (device == null || epoch != _epoch) return;
        _ble = device;
        await device.connect(timeout: const Duration(seconds: 15));
        if (epoch != _epoch) { await device.disconnect(); return; }
        final services = await device.discoverServices();
        if (!mounted || epoch != _epoch) return;
        final chars = services.expand((s)=>s.characteristics).where((c)=>c.properties.notify || c.properties.indicate).toList();
        final ch = await _pick('Select NMEA notification characteristic', chars, (c)=>c.uuid.toString());
        if (ch == null || epoch != _epoch) { await _stop(); return; }
        _input = ch.onValueReceived.listen((bytes) { if (epoch == _epoch) _receive(bytes); });
        await ch.setNotifyValue(true);
      } else {
        final devices = await UsbSerial.listDevices();
        final d = await _pick('USB serial receiver', devices, (d)=>d.productName ?? d.deviceName);
        if (d == null || epoch != _epoch) return;
        final port = await d.create();
        if (port == null) throw StateError('Unsupported USB serial device');
        if (epoch != _epoch) { await port.close(); return; }
        _usb = port;
        if (!await port.open()) throw StateError('USB open failed');
        await port.setPortParameters(_baud, UsbPort.DATABITS_8, UsbPort.STOPBITS_1, UsbPort.PARITY_NONE);
        if (epoch != _epoch) { await port.close(); return; }
        _input = port.inputStream?.listen((bytes) { if (epoch == _epoch) _receive(bytes); });
      }
      if (mounted && epoch == _epoch) setState(() => _status = 'READ ONLY — awaiting NMEA');
    } catch (_) {
      await _stop();
      if (mounted) setState(() => _status = 'Connection failed or permission denied');
    } finally { if (mounted) setState(() => _busy = false); }
  }
  void _imu() {
    if (_accel != null || _gyro != null) return;
    _accel = accelerometerEventStream(samplingPeriod: const Duration(milliseconds: 250)).listen((e) {
      if (mounted) setState(() { _append(_accHistory,[e.x,e.y,e.z]); _tilt = stationaryGravity(e.x,e.y,e.z) ? tilt(e.x,e.y,e.z) : null; _a = '${e.x.toStringAsFixed(2)}, ${e.y.toStringAsFixed(2)}, ${e.z.toStringAsFixed(2)} m/s²'; });
    }, onError: (Object e) { if (mounted) setState(() => _a = 'Unavailable'); });
    _gyro = gyroscopeEventStream(samplingPeriod: const Duration(milliseconds: 250)).listen((e) {
      if (mounted) setState(() { if (!diagnosticGyro(e.x,e.y,e.z)) { _g = 'Invalid sample'; return; } _append(_gyroHistory,[e.x,e.y,e.z]); _g = '${e.x.toStringAsFixed(2)}, ${e.y.toStringAsFixed(2)}, ${e.z.toStringAsFixed(2)} rad/s'; });
    }, onError: (Object e) { if (mounted) setState(() => _g = 'Unavailable'); });
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached || state == AppLifecycleState.hidden) unawaited(_stop());
  }
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refresh?.cancel();
    unawaited(_stop());
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('V$appVersionShort ${tr('Hardware diagnostics')}')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      Text(tr('READ ONLY — STEERING DISABLED')),
      Text(_status),
      OutlinedButton(onPressed: _busy ? null : ()=>_connect(true), child: Text(tr('Scan BLE receiver'))),
      DropdownButton<int>(value: _baud, items: [9600,38400,115200].map((b)=>DropdownMenuItem(value:b,child:Text('$b baud'))).toList(), onChanged: _busy ? null : (b)=>setState(()=>_baud=b ?? 9600)),
      OutlinedButton(onPressed: _busy ? null : ()=>_connect(false), child: Text(tr('Connect USB serial'))),
      OutlinedButton(onPressed: _stop, child: Text(tr('Disconnect / stop sensors'))),
      Text('NMEA accepted: ${_stream.accepted}; rejected: ${_stream.rejected}'),
      Text('${tr('Receiver data quality')}: ${tr(receiverQuality(_stream.receivedAt, DateTime.now(), connected: _ble != null || _usb != null).name)}'),
      Text('${tr('Receiver-reported fix')}: ${tr(diagnoseFix(_stream.latest, _stream.receivedAt, DateTime.now(), connected: _ble != null || _usb != null).name)}'),
      Text(tr('Diagnostic only — not independently verified RTK')),
      Text('Last received: ${_stream.receivedAt ?? "none"}'),
      for (final e in (_stream.latest ?? <String,String>{}).entries) Text('${e.key}: ${e.value}'),
      const Divider(),
      OutlinedButton(onPressed: _imu, child: Text(tr('Start phone IMU'))),
      Text('Accelerometer XYZ: $_a'),
      Text('Gyroscope XYZ: $_g'),
      if (_tilt != null && _accel != null)
        Text('Diagnostic roll / pitch: ${(_tilt![0]-(_reference?[0] ?? 0)).toStringAsFixed(1)} / ${(_tilt![1]-(_reference?[1] ?? 0)).toStringAsFixed(1)}°'),
      OutlinedButton(onPressed: _tilt == null || _accel == null ? null : () => setState(()=>_reference=List<double>.of(_tilt!)), child: Text(tr('Set stationary tilt reference'))),
      OutlinedButton(onPressed: ()=>setState(()=>_reference=null), child: Text(tr('Clear reference'))),
      const Text('Tilt estimate only; hold stationary. Not calibrated sensor fusion. XYZ: red / green / blue'),
      SizedBox(height:120,child:CustomPaint(painter:_Trace(List.of(_accHistory),20))),
      SizedBox(height:120,child:CustomPaint(painter:_Trace(List.of(_gyroHistory),4))),
      const Text('Phone IMU is not a calibrated tractor IMU. BLE notification subscription and USB line setup are transport configuration only. No steering commands.'),
    ]),
  );
}

class _Trace extends CustomPainter {
  final List<List<double>> samples;
  final double scale;
  _Trace(this.samples,this.scale);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(Offset(0,size.height/2),Offset(size.width,size.height/2),Paint()..color=Colors.grey);
    for(var axis=0;axis<3;axis++){
      final path=Path();
      for(var i=0;i<samples.length;i++){
        final x=i*size.width/119;
        final y=size.height/2-(samples[i][axis]/scale).clamp(-1.0,1.0)*size.height/2;
        if(i==0){path.moveTo(x,y);}else{path.lineTo(x,y);}
      }
      canvas.drawPath(path,Paint()..color=[Colors.red,Colors.green,Colors.blue][axis]..style=PaintingStyle.stroke..strokeWidth=2);
    }
  }
  @override
  bool shouldRepaint(covariant _Trace oldDelegate)=>true;
}
