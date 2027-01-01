import 'package:flutter/material.dart';

import '../gnss/field_review.dart';
import 'strings.dart';
import 'theme.dart';

class FieldReviewCard extends StatelessWidget {
  const FieldReviewCard({
    super.key,
    required this.review,
    required this.captureIssue,
    required this.dirty,
    required this.busy,
    required this.onCapture,
    required this.onUndo,
    required this.onSave,
    required this.onOpen,
    required this.onReset,
  });

  final FieldReview review;
  final String? captureIssue;
  final bool dirty, busy;
  final VoidCallback onCapture, onUndo, onSave, onOpen, onReset;

  @override
  Widget build(BuildContext context) {
    final n = review.points.length;
    final valid = review.error == null;
    final theme = Theme.of(context).textTheme;
    Widget stat(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(tr(label), style: theme.labelMedium),
        Text(value, style: theme.titleMedium?.copyWith(color: RtColors.blue)),
      ],
    );
    String area(double v) => v < 0.001 ? '<0.001' : v.toStringAsFixed(3);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.polyline_outlined, color: RtColors.blue),
            const SizedBox(width: 10),
            Expanded(child: Text(tr('Field boundary'), style: theme.titleLarge)),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 16, runSpacing: 6, children: [
            Text(tr('{n} of 500 points', {'n': n})),
            if (dirty || n > 0)
              Text(tr(dirty ? 'Unsaved changes' : 'Saved on device'),
                  style: TextStyle(color: dirty ? RtColors.amber : RtColors.ok)),
          ]),
          const Divider(height: 24),
          if (valid)
            Wrap(spacing: 24, runSpacing: 12, children: [
              stat('Acres', area(review.acres!)),
              stat('Hectares', area(review.hectares!)),
              stat('Area', '${review.squareMetres!.toStringAsFixed(1)} m²'),
              stat('Perimeter', '${review.perimeter!.toStringAsFixed(1)} m'),
            ])
          else
            Text(n < 3
                ? tr('Mark at least three corners in order.')
                : tr(review.error!)),
          const SizedBox(height: 12),
          Text(tr(captureIssue ?? 'Ready to mark a corner'),
              style: TextStyle(color: captureIssue == null
                  ? RtColors.ok : RtColors.amber)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton(
              onPressed: busy || captureIssue != null ? null : onCapture,
              child: Text(tr('Add point')),
            ),
            OutlinedButton(
              onPressed: busy || n == 0 ? null : onUndo,
              child: Text(tr('Undo point')),
            ),
            OutlinedButton(
              onPressed: busy || !valid || !dirty ? null : onSave,
              child: Text(tr('Save boundary locally')),
            ),
            OutlinedButton(
              onPressed: busy ? null : onOpen,
              child: Text(tr('Open saved field')),
            ),
            TextButton(
              onPressed: busy || n == 0 ? null : onReset,
              child: Text(tr('New boundary')),
            ),
          ]),
          const SizedBox(height: 10),
          Text(tr('Phone GPS estimates only. Do not use for surveying or steering.'),
              style: theme.bodySmall),
        ]),
      ),
    );
  }
}
