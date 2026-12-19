import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:usb_serial/usb_serial.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../gnss/nmea_stream.dart';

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
  final _stream = NmeaStream();
  String _status = 'OFFLINE';
  String _a = 'OFFLINE', _g = 'OFFLINE';
  bool _busy = false;
  int _epoch = 0;
  int _baud = 9600;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }
  void _receive(List<int> bytes) {
    if (mounted) setState(() => _stream.add(bytes));
  }
  Future<void> _stop() async {
    ++_epoch;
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
        if (values.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No compatible devices found')),
      ]));
  }
  Future<void> _connect(bool ble) async {
    if (_busy) return;
    setState(() => _busy = true);
    await _stop();
    final epoch = _epoch;
    try {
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
        final chars = services.expand((s)=>s.characteristics).where((c)=>c.properties.notify || c.properties.indicate).toList();
        final ch = await _pick('Select NMEA notification characteristic', chars, (c)=>c.uuid.toString());
        if (ch == null || epoch != _epoch) { await _stop(); return; }
        _input = ch.onValueReceived.listen(_receive);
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
        _input = port.inputStream?.listen(_receive);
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
      if (mounted) setState(() => _a = '${e.x.toStringAsFixed(2)}, ${e.y.toStringAsFixed(2)}, ${e.z.toStringAsFixed(2)} m/s²');
    }, onError: (Object e) { if (mounted) setState(() => _a = 'Unavailable'); });
    _gyro = gyroscopeEventStream(samplingPeriod: const Duration(milliseconds: 250)).listen((e) {
      if (mounted) setState(() => _g = '${e.x.toStringAsFixed(2)}, ${e.y.toStringAsFixed(2)}, ${e.z.toStringAsFixed(2)} rad/s');
    }, onError: (Object e) { if (mounted) setState(() => _g = 'Unavailable'); });
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached || state == AppLifecycleState.hidden) unawaited(_stop());
  }
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_stop());
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('V10.5 Hardware diagnostics')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      const Text('READ ONLY — STEERING DISABLED'),
      Text(_status),
      OutlinedButton(onPressed: _busy ? null : ()=>_connect(true), child: const Text('Scan BLE receiver')),
      DropdownButton<int>(value: _baud, items: [9600,38400,115200].map((b)=>DropdownMenuItem(value:b,child:Text('$b baud'))).toList(), onChanged: _busy ? null : (b)=>setState(()=>_baud=b ?? 9600)),
      OutlinedButton(onPressed: _busy ? null : ()=>_connect(false), child: const Text('Connect USB serial')),
      OutlinedButton(onPressed: _stop, child: const Text('Disconnect / stop sensors')),
      Text('NMEA accepted: ${_stream.accepted}; rejected: ${_stream.rejected}'),
      Text('Last received: ${_stream.receivedAt ?? "none"}'),
      for (final e in (_stream.latest ?? <String,String>{}).entries) Text('${e.key}: ${e.value}'),
      const Divider(),
      OutlinedButton(onPressed: _imu, child: const Text('Start phone IMU')),
      Text('Accelerometer XYZ: $_a'),
      Text('Gyroscope XYZ: $_g'),
      const Text('Phone IMU is not a calibrated tractor IMU. BLE notification subscription and USB line setup are transport configuration only. No steering commands.'),
    ]),
  );
}
