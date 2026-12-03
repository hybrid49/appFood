import 'package:flutter/material.dart';

import '../models/info_provenance.dart';

class ProvenanceHint extends StatelessWidget {
  const ProvenanceHint({
    super.key,
    this.confidence,
    this.provenance,
    this.timestampSeconds,
  });

  final String? confidence;
  final String? provenance;
  final int? timestampSeconds;

  @override
  Widget build(BuildContext context) {
    final source = InfoProvenance.sourceLabel(provenance);
    final level = InfoProvenance.confidenceLabel(confidence);
    if (source == null && level == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final uncertain = InfoProvenance.isUncertain(confidence);
    final parts = <String>[
      if (source != null) source,
      if (level != null) level,
      if (timestampSeconds != null) '${timestampSeconds}s',
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        parts.join(' · '),
        style: theme.textTheme.labelSmall?.copyWith(
          color: uncertain
              ? theme.colorScheme.tertiary
              : theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
