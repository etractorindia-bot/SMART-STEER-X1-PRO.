import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_info.dart';
import '../cloud/cloud_service.dart';
import '../cloud/cloud_sync.dart';
import '../cloud/firebase_rest.dart';
import '../models/field_config.dart';
import '../planning/coverage_planner.dart';
import '../simulation/simulation_controller.dart';
import 'field_painter.dart';
import 'account_screen.dart';
import 'format.dart';
import 'theme.dart';
import 'widgets.dart';

class TerminalScreen extends StatefulWidget {
  const TerminalScreen({super.key});

  @override
  State<TerminalScreen> createState() => _TerminalScreenState();
}

class _TerminalScreenState extends State<TerminalScreen>
    with WidgetsBindingObserver {
  final SimulationController _sim = SimulationController();
  final Map<ConfigField, TextEditingController> _inputs = {
    for (final f in ConfigField.values)
      f: TextEditingController(
          text: formatNumber(FieldConfig.defaults.valueOf(f))),
  };
  final TextEditingController _fieldName = TextEditingController(text: 'Field 1');
  late final CloudSync _sync;
  final TransformationController _zoom = TransformationController();
  SimState _lastState = SimState.idle;
  Map<ConfigField, String> _errors = const {};
  /// null = automatic: shown on tablets, hidden on phones until toggled.
  bool? _showConfigChoice;
  bool get _showConfig => _showConfigChoice ?? MediaQuery.sizeOf(context).width >= 900;
  bool get _shortScreen => MediaQuery.sizeOf(context).height < 500;

  static const _labels = {
    ConfigField.length: ('Field length', 'm'),
    ConfigField.width: ('Field width', 'm'),
    ConfigField.implementWidth: ('Implement width', 'm'),
    ConfigField.headland: ('Headland', 'm'),
    ConfigField.overlap: ('Overlap', '%'),
    ConfigField.turnRadius: ('Min. turn radius', 'm'),
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sim.load(FieldConfig.defaults);
    _sync = CloudSync(
      sim: _sim,
      fieldName: () => _fieldName.text.trim().isEmpty ? 'Field' : _fieldName.text.trim(),
      report: _buildReport,
    );
    _sim.addListener(_watchCompletion);
  }

  void _watchCompletion() {
    final s = _sim.state;
    if (s == SimState.completed && _lastState != SimState.completed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showCompleted();
      });
    }
    _lastState = s;
  }

  void _showCompleted() {
    final p = _sim.plan;
    if (p == null) return;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.verified, color: RtColors.ok, size: 40),
        title: const Text('Field complete'),
        content: Text(
          '${p.passCount} passes · ${formatDistance(_sim.distance)}\n'
          'Worked ${formatAcres(_sim.workedAreaM2)} (${formatHectares(_sim.workedAreaM2)})\n'
          'Field time ${formatDuration(_sim.totalMissionSeconds)} at '
          '${_sim.speedKmh.toStringAsFixed(1)} km/h',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _copyReport();
            },
            child: const Text('Copy report'),
          ),
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Done')),
        ],
      ),
    );
  }

  /// Large, glanceable guidance read-out for the cab.
  Widget _hud(CoveragePlan plan) {
    final d = _sim.distance;
    final pass = plan.passes[plan.passIndexAt(d)];
    String cue;
    IconData icon;
    Color color;
    switch (_sim.state) {
      case SimState.completed:
        (cue, icon, color) = ('Field complete', Icons.flag, RtColors.ok);
      case SimState.idle || SimState.ready:
        (cue, icon, color) = ('Ready at A', Icons.navigation, RtColors.blue);
      case SimState.paused:
        (cue, icon, color) = ('Paused', Icons.pause_circle, RtColors.amber);
      case SimState.running:
        if (_sim.isWorking) {
          final left = pass.endDistance - d;
          final last = pass.index == plan.passCount - 1;
          (cue, icon, color) = (
            last ? 'Finish in ${left.toStringAsFixed(0)} m' : 'Turn in ${left.toStringAsFixed(0)} m',
            Icons.straight,
            RtColors.swath,
          );
        } else {
          (cue, icon, color) = ('Turning — lift implement', Icons.u_turn_right, RtColors.amber);
        }
    }
    return Container(
      padding: _shortScreen
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 5)
          : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('PASS ${pass.index + 1} / ${plan.passCount}',
              style: TextStyle(fontSize: _shortScreen ? 15 : 20, fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()])),
          const SizedBox(height: 2),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Text(cue, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
          ]),
        ],
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _sim.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sim.removeListener(_watchCompletion);
    _sync.dispose();
    _zoom.dispose();
    _sim.dispose();
    _fieldName.dispose();
    for (final c in _inputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  double _parse(ConfigField f) =>
      double.tryParse(_inputs[f]!.text.trim().replaceAll(',', '.')) ??
      double.nan;

  FieldConfig _readConfig() => FieldConfig(
        length: _parse(ConfigField.length),
        width: _parse(ConfigField.width),
        implementWidth: _parse(ConfigField.implementWidth),
        headland: _parse(ConfigField.headland),
        overlapPercent: _parse(ConfigField.overlap),
        minTurnRadius: _parse(ConfigField.turnRadius),
      );

  bool get _configDirty {
    final plan = _sim.plan;
    if (plan == null) return true;
    for (final f in ConfigField.values) {
      final v = _parse(f);
      if (!v.isFinite || (v - plan.config.valueOf(f)).abs() > 1e-9) {
        return true;
      }
    }
    return false;
  }

  void _generate() {
    FocusScope.of(context).unfocus();
    final config = _readConfig();
    final errors = config.validate();
    setState(() => _errors = errors);
    if (errors.isNotEmpty) {
      _toast('Check the highlighted values');
      return;
    }
    _sim.load(config);
    final plan = _sim.plan!;
    _toast(plan.turnsFitHeadland
        ? 'Plan ready: ${plan.passCount} passes'
        : 'Plan ready — turns need a ${plan.requiredHeadland.toStringAsFixed(1)} m headland');
  }

  void _resetDefaults() {
    for (final f in ConfigField.values) {
      _inputs[f]!.text = formatNumber(FieldConfig.defaults.valueOf(f));
    }
    setState(() => _errors = const {});
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ));
  }

  Future<void> _copyReport() async {
    await Clipboard.setData(ClipboardData(text: _buildReport()));
    if (mounted) _toast('Mission report copied to clipboard');
  }

  String _buildReport() {
    final p = _sim.plan!;
    final c = p.config;
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = '${now.year}-${two(now.month)}-${two(now.day)} '
        '${two(now.hour)}:${two(now.minute)}';
    final turn = switch (p.turnType) {
      TurnType.uTurn => 'U-turn',
      TurnType.omega => 'bulb (omega) turn',
      TurnType.none => 'none',
    };
    return [
      '$appBrand — $appName V$appVersionShort',
      'SIMULATION REPORT — no steering output',
      'Generated: $stamp',
      if (cloud.deviceName.isNotEmpty) 'Tractor: ${cloud.deviceName}',
      'Field name: ${_fieldName.text.trim().isEmpty ? 'Field' : _fieldName.text.trim()}',
      '',
      'Field: ${formatNumber(c.length)} × ${formatNumber(c.width)} m = '
          '${formatAcres(c.areaM2)} (${formatHectares(c.areaM2)})',
      'Implement: ${formatNumber(c.implementWidth)} m, overlap '
          '${formatNumber(c.overlapPercent)}% '
          '(effective ${p.effectiveOverlapPercent.toStringAsFixed(1)}%)',
      'Headland: ${formatNumber(c.headland)} m, min turn radius '
          '${formatNumber(c.minTurnRadius)} m',
      'Plan: ${p.passCount} passes × ${p.passLength.toStringAsFixed(1)} m, '
          'spacing ${p.spacing.toStringAsFixed(2)} m, $turn',
      'Headland check: ${p.turnsFitHeadland ? 'OK' : 'needs ≥ ${p.requiredHeadland.toStringAsFixed(1)} m'}',
      '',
      'Status: ${_stateLabel(_sim.state)}',
      'Progress: ${(_sim.progress * 100).toStringAsFixed(1)}% '
          '(pass ${_sim.currentPass}/${p.passCount})',
      'Distance: ${formatDistance(_sim.distance)} of ${formatDistance(p.totalDistance)}',
      'Worked: ${formatAcres(_sim.workedAreaM2)} of ${formatAcres(p.coveredAreaM2)} workable',
      'Speed: ${_sim.speedKmh.toStringAsFixed(1)} km/h '
          '(turns ${(_sim.speedKmh * SimulationController.turnSpeedFactor).toStringAsFixed(1)} km/h)',
      'Field time: ${formatDuration(_sim.totalMissionSeconds)} total, '
          '${formatDuration(_sim.remainingSeconds)} remaining',
    ].join('\n');
  }

  Widget _cloudChip() {
    final (String label, Color color, IconData icon) = switch (cloud.status) {
      CloudStatus.disabled => ('CLOUD OFF', Colors.white38, Icons.cloud_off),
      CloudStatus.signedOut => ('SIGN IN', RtColors.amber, Icons.cloud_outlined),
      CloudStatus.needsLicence => ('ACTIVATE', RtColors.amber, Icons.key),
      CloudStatus.ready => cloud.lastError == null
          ? ('CLOUD', RtColors.ok, Icons.cloud_done)
          : ('CLOUD ERR', RtColors.amber, Icons.cloud_sync),
    };
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: _openAccount,
      child: StatusChip(label: label, color: color, icon: icon),
    );
  }

  void _openAccount() {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AccountScreen()));
  }

  Future<void> _saveFieldToCloud() async {
    final config = _readConfig();
    final errors = config.validate();
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      _toast('Fix the highlighted values first');
      return;
    }
    try {
      await cloud.saveField(_fieldName.text, config);
      if (mounted) _toast('Field saved to cloud');
    } on CloudException catch (e) {
      if (mounted) _toast(e.message);
    }
  }

  Future<void> _openCloudFields() async {
    final picked = await showDialog<CloudField>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cloud fields'),
        content: SizedBox(
          width: 420,
          height: 320,
          child: FutureBuilder<List<CloudField>>(
            future: cloud.listFields(),
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) return Center(child: Text('${snap.error}'));
              final fields = snap.data ?? const <CloudField>[];
              if (fields.isEmpty) {
                return const Center(child: Text('No saved fields yet.'));
              }
              return ListView.separated(
                itemCount: fields.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final f = fields[i];
                  return ListTile(
                    title: Text(f.name),
                    subtitle: Text('${formatNumber(f.config.length)} × '
                        '${formatNumber(f.config.width)} m · '
                        '${formatAcres(f.config.areaM2)} · '
                        'implement ${formatNumber(f.config.implementWidth)} m'),
                    onTap: () => Navigator.of(context).pop(f),
                  );
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    _fieldName.text = picked.name;
    for (final f in ConfigField.values) {
      _inputs[f]!.text = formatNumber(picked.config.valueOf(f));
    }
    setState(() => _errors = const {});
    _generate();
  }

  static String _stateLabel(SimState s) => switch (s) {
        SimState.idle => 'IDLE',
        SimState.ready => 'READY',
        SimState.running => 'RUNNING',
        SimState.paused => 'PAUSED',
        SimState.completed => 'COMPLETE',
      };

  static Color _stateColor(SimState s) => switch (s) {
        SimState.idle => Colors.white54,
        SimState.ready => RtColors.blue,
        SimState.running => RtColors.ok,
        SimState.paused => RtColors.amber,
        SimState.completed => RtColors.swath,
      };

  void _showAbout() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/logo.png', width: 44, height: 44),
          ),
          const SizedBox(width: 12),
          const Expanded(child: Text(appName)),
        ]),
        content: const SingleChildScrollView(
          child: Text(
            'Version $appVersion\n\n'
            'Guidance planning simulator for ROBOTRAC tractors.\n\n'
            '• Plans straight AB passes with headland U-turns or bulb '
            '(omega) turns based on the minimum turning radius.\n'
            '• Simulates travel at the set speed; turns run at 60 % speed.\n\n'
            'SIMULATION ONLY. This app does not read GNSS/RTK, '
            'does not send steering commands and must not be used to '
            'control a vehicle.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([_sim, cloud]),
        builder: (context, _) => Scaffold(
          appBar: _appBar(),
          body: SafeArea(
            child: LayoutBuilder(builder: (context, box) {
              final compact = box.maxWidth < 760;
              final leftW = compact ? 230.0 : 270.0;
              final rightW = compact ? 210.0 : 250.0;
              return Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_showConfig) ...[
                      SizedBox(width: leftW, child: _configPanel()),
                      const SizedBox(width: 8),
                    ],
                    Expanded(child: _fieldView()),
                    const SizedBox(width: 8),
                    SizedBox(width: rightW, child: _missionPanel()),
                  ],
                ),
              );
            }),
          ),
        ),
      );

  PreferredSizeWidget _appBar() => AppBar(
        titleSpacing: 8,
        leading: IconButton(
          tooltip: _showConfig ? 'Hide field setup' : 'Show field setup',
          icon: Icon(_showConfig ? Icons.menu_open : Icons.tune),
          onPressed: () => setState(() => _showConfigChoice = !_showConfig),
        ),
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.asset('assets/logo.png', height: 36, width: 36),
          ),
          const SizedBox(width: 10),
          const Flexible(
            child: Text(
              'RT SMART STEER X1 PRO',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5),
            ),
          ),
        ]),
        actions: [
          Center(
            child: StatusChip(
              label: _stateLabel(_sim.state),
              color: _stateColor(_sim.state),
              icon: _sim.isRunning ? Icons.play_arrow : Icons.circle,
            ),
          ),
          const SizedBox(width: 8),
          Center(child: _cloudChip()),
          const SizedBox(width: 8),
          const Center(
            child: StatusChip(
              label: 'RTK OFFLINE',
              color: Colors.white54,
              icon: Icons.satellite_alt,
            ),
          ),
          IconButton(
            tooltip: 'About',
            icon: const Icon(Icons.info_outline),
            onPressed: _showAbout,
          ),
        ],
      );

  // ---------------------------------------------------------------- config

  Widget _configPanel() {
    final editable = _sim.canEditConfig;
    final plan = _sim.plan;
    return PanelCard(
      padding: EdgeInsets.zero,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const SectionTitle('FIELD SETUP'),
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextField(
              controller: _fieldName,
              enabled: editable,
              maxLength: 80,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Field name', counterText: ''),
            ),
          ),
          for (final f in ConfigField.values) _input(f, editable),
          if (_configDirty && plan != null && _errors.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Values changed — generate to update the plan.',
                  style: TextStyle(fontSize: 12, color: RtColors.amber)),
            ),
          FilledButton.icon(
            onPressed: editable ? _generate : null,
            icon: const Icon(Icons.route),
            label: const Text('Generate AB plan'),
          ),
          const SizedBox(height: 6),
          if (cloud.enabled)
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: editable && cloud.signedIn && !cloud.busy ? _saveFieldToCloud : null,
                  icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                  label: const Text('Save'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: editable && cloud.signedIn ? _openCloudFields : null,
                  icon: const Icon(Icons.cloud_download_outlined, size: 18),
                  label: const Text('Load'),
                ),
              ),
            ]),
          TextButton(
            onPressed: editable ? _resetDefaults : null,
            child: const Text('Restore defaults'),
          ),
          if (plan != null) ...[
            const Divider(height: 24),
            const SectionTitle('PLAN'),
            _kv('Passes', '${plan.passCount}'),
            _kv('Pass length', '${plan.passLength.toStringAsFixed(1)} m'),
            _kv('Spacing', '${plan.spacing.toStringAsFixed(2)} m'),
            _kv('Eff. overlap',
                '${plan.effectiveOverlapPercent.toStringAsFixed(1)} %'),
            _kv(
                'Turns',
                switch (plan.turnType) {
                  TurnType.uTurn => '${plan.turnCount} × U-turn',
                  TurnType.omega => '${plan.turnCount} × bulb',
                  TurnType.none => 'none',
                }),
            _kv('Total path', formatDistance(plan.totalDistance)),
            const SizedBox(height: 8),
            _headlandCheck(plan),
          ],
        ],
      ),
    );
  }

  Widget _input(ConfigField f, bool enabled) {
    final (label, unit) = _labels[f]!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: _inputs[f],
        enabled: enabled,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        textInputAction: f == ConfigField.values.last
            ? TextInputAction.done
            : TextInputAction.next,
        onChanged: (_) => setState(() {
          if (_errors.containsKey(f)) {
            _errors = Map.of(_errors)..remove(f);
          }
        }),
        onSubmitted: f == ConfigField.values.last ? (_) => _generate() : null,
        decoration: InputDecoration(
          labelText: label,
          suffixText: unit,
          errorText: _errors[f],
          errorMaxLines: 2,
        ),
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(
              child: Text(k,
                  style: const TextStyle(fontSize: 13, color: Colors.white60))),
          Text(v,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _headlandCheck(CoveragePlan plan) {
    final ok = plan.turnsFitHeadland;
    final color = ok ? RtColors.ok : RtColors.amber;
    final text = plan.turnType == TurnType.none
        ? 'Single pass — no turns needed.'
        : ok
            ? 'Turns fit inside the ${formatNumber(plan.config.headland)} m headland.'
            : 'Turns need a ${plan.requiredHeadland.toStringAsFixed(1)} m headland. '
                'Increase the headland or use a skip-row pattern.';
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ok ? Icons.check_circle : Icons.warning_amber,
              size: 18, color: color),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ field view

  Widget _fieldView() {
    final plan = _sim.plan;
    return PanelCard(
      padding: const EdgeInsets.all(6),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              color: RtColors.amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              'SIMULATION ONLY — STEERING OUTPUT DISABLED',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: RtColors.amber,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: plan == null
                ? const Center(child: Text('Generate a plan to begin'))
                : Stack(
                    children: [
                      Positioned.fill(
                        child: ClipRect(
                          child: InteractiveViewer(
                            transformationController: _zoom,
                            minScale: 1,
                            maxScale: 10,
                            child: Stack(children: [
                              Positioned.fill(
                                child: RepaintBoundary(
                                  child: CustomPaint(painter: FieldBasePainter(plan)),
                                ),
                              ),
                              Positioned.fill(
                                child: RepaintBoundary(
                                  child: CustomPaint(painter: FieldProgressPainter(_sim)),
                                ),
                              ),
                            ]),
                          ),
                        ),
                      ),
                      Positioned(top: 6, right: 6, child: _hud(plan)),
                      Positioned(
                        right: 6,
                        bottom: 4,
                        child: ValueListenableBuilder<Matrix4>(
                          valueListenable: _zoom,
                          builder: (context, m, _) => m.getMaxScaleOnAxis() > 1.01
                              ? FilledButton.tonalIcon(
                                  onPressed: () => _zoom.value = Matrix4.identity(),
                                  icon: const Icon(Icons.zoom_out_map, size: 18),
                                  label: const Text('Fit'),
                                )
                              : const Text('Pinch to zoom',
                                  style: TextStyle(fontSize: 11, color: Colors.white38)),
                        ),
                      ),
                      if (!_shortScreen)
                      const Positioned(
                        left: 8,
                        bottom: 6,
                        child: Wrap(spacing: 10, children: [
                          LegendDot(RtColors.blue, 'A'),
                          LegendDot(RtColors.red, 'B'),
                          LegendDot(RtColors.swath, 'Worked'),
                          LegendDot(RtColors.amber, 'Active line'),
                        ]),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: _sim.progress, minHeight: 6),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------- mission panel

  Widget _missionPanel() {
    final plan = _sim.plan;
    final hasPlan = plan != null;
    final working = _sim.isWorking;
    return PanelCard(
      padding: EdgeInsets.zero,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const SectionTitle('MISSION'),
          _statRow(
            StatTile(
              label: 'PROGRESS',
              value: '${(_sim.progress * 100).toStringAsFixed(1)}%',
              sub: plan == null
                  ? null
                  : 'Pass ${_sim.currentPass} / ${plan.passCount}',
            ),
            StatTile(
              label: 'SPEED',
              value: _sim.currentSpeedKmh.toStringAsFixed(1),
              sub: _sim.isRunning
                  ? (working ? 'km/h · working' : 'km/h · turning')
                  : 'km/h',
              color: working && _sim.isRunning ? RtColors.swath : null,
            ),
          ),
          _statRow(
            StatTile(
              label: 'FIELD',
              value: plan == null ? '--' : formatAcres(plan.config.areaM2),
              sub: plan == null ? null : formatHectares(plan.config.areaM2),
            ),
            StatTile(
              label: 'WORKED',
              value: formatAcres(_sim.workedAreaM2),
              sub: formatHectares(_sim.workedAreaM2),
            ),
          ),
          _statRow(
            StatTile(
              label: 'DISTANCE',
              value: formatDistance(_sim.distance),
              sub: plan == null
                  ? null
                  : 'of ${formatDistance(plan.totalDistance)}',
            ),
            StatTile(
              label: 'TIME LEFT',
              value: plan == null ? '--' : formatDuration(_sim.remainingSeconds),
              sub: plan == null
                  ? null
                  : 'of ${formatDuration(_sim.totalMissionSeconds)}',
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            const Text('Target speed', style: TextStyle(fontSize: 13)),
            const Spacer(),
            Text('${_sim.speedKmh.toStringAsFixed(1)} km/h',
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
          Slider(
            value: _sim.speedKmh,
            min: SimulationController.minSpeedKmh,
            max: SimulationController.maxSpeedKmh,
            divisions: 28,
            label: '${_sim.speedKmh.toStringAsFixed(1)} km/h',
            onChanged: _sim.setSpeed,
          ),
          const Text('Simulation rate', style: TextStyle(fontSize: 13)),
          const SizedBox(height: 6),
          SegmentedButton<int>(
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: [
              for (final s in SimulationController.timeScales)
                ButtonSegment<int>(value: s, label: Text('$s×')),
            ],
            selected: {_sim.timeScale},
            onSelectionChanged: (sel) => _sim.setTimeScale(sel.first),
          ),
          const SizedBox(height: 14),
          _primaryButton(hasPlan),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: hasPlan && _sim.state != SimState.ready
                    ? _sim.reset
                    : null,
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text('Reset'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: hasPlan ? _copyReport : null,
                icon: const Icon(Icons.copy_all, size: 18),
                label: const Text('Report'),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _statRow(Widget a, Widget b) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: a),
              const SizedBox(width: 6),
              Expanded(child: b),
            ],
          ),
        ),
      );

  Widget _primaryButton(bool hasPlan) {
    final (IconData icon, String label, VoidCallback? action) =
        switch (_sim.state) {
      SimState.idle => (Icons.play_arrow, 'Start simulation', null),
      SimState.ready => (Icons.play_arrow, 'Start simulation', _sim.start),
      SimState.running => (Icons.pause, 'Pause', _sim.pause),
      SimState.paused => (Icons.play_arrow, 'Resume', _sim.start),
      SimState.completed => (Icons.replay, 'Run again', _sim.start),
    };
    return FilledButton.icon(
      onPressed: hasPlan ? action : null,
      style: FilledButton.styleFrom(
        backgroundColor:
            _sim.isRunning ? RtColors.amber : Theme.of(context).colorScheme.primary,
        foregroundColor: _sim.isRunning ? Colors.black : Colors.white,
        minimumSize: const Size.fromHeight(48),
      ),
      icon: Icon(icon),
      label: Text(label),
    );
  }
}
