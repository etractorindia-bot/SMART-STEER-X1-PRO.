import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../gnss/phone_track.dart';
import 'local_sketch.dart';
import 'strings.dart';
import 'theme.dart';

class TrackSummary extends StatelessWidget {
  const TrackSummary(this.track, {super.key});
  final PhoneTrack track;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleLarge;
    Widget metric(String key, String value) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr(key), style: Theme.of(context).textTheme.labelMedium),
        Text(value, style: style?.copyWith(color: RtColors.blue)),
      ],
    );
    return Wrap(spacing: 24, runSpacing: 10, children: [
      metric('Distance', '${track.metres.toStringAsFixed(1)} m'),
      metric('Points', '${track.points.length}'),
      metric('Sections', '${track.starts.length}'),
    ]);
  }
}

/// Saved tracks never replace the live recording, field draft or GPS position.
class TrackReview extends StatefulWidget {
  const TrackReview({super.key, required this.track, required this.id});
  final PhoneTrack track;
  final int id;
  @override
  State<TrackReview> createState() => _TrackReviewState();
}

class _TrackReviewState extends State<TrackReview> {
  final _zoom = TransformationController();
  bool _exporting = false;

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    var result = 'Export failed';
    try {
      final path = await FilePicker.platform.saveFile(
        dialogTitle: tr('Export track CSV'),
        fileName: 'smart-steer-track-${widget.id}.csv',
        bytes: Uint8List.fromList(utf8.encode(widget.track.csv())),
      );
      result = path == null ? 'Export cancelled' : 'Track exported';
    } catch (_) {
      result = 'Export failed';
    }
    if (!mounted) return;
    setState(() => _exporting = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(result))));
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    return Scaffold(
      appBar: AppBar(title: Text('${tr('Track')} #${widget.id}')),
      body: SafeArea(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(tr('READ ONLY — STEERING DISABLED'),
              style: const TextStyle(color: RtColors.amber)),
          const SizedBox(height: 16),
          TrackSummary(track),
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              height: 300,
              child: InteractiveViewer(
                transformationController: _zoom,
                maxScale: 12,
                child: CustomPaint(
                  painter: LocalSketch(const [], track.points, null, false, track.starts),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          Wrap(alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(tr('Pinch to zoom')),
            TextButton.icon(
              icon: const Icon(Icons.zoom_out_map),
              onPressed: () => _zoom.value = Matrix4.identity(),
              label: Text(tr('Fit')),
            ),
          ]),
          Text(tr('Circles mark section starts. Squares mark ends.')),
          Text(tr('Local sketch only. Do not use for navigation.')),
          const Divider(height: 32),
          Text(tr('CSV includes coordinates for this track only.')),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _exporting ? null : _export,
            icon: const Icon(Icons.file_download_outlined),
            label: Text(tr('Export track CSV')),
          ),
        ],
      )),
    );
  }
}
