import 'package:flutter/material.dart';

import '../dashboard_data.dart';

class SummaryCards extends StatelessWidget {
  const SummaryCards({super.key, required this.totals});

  final StateTotals totals;

  @override
  Widget build(BuildContext context) {
    final cards = <_CardSpec>[
      _CardSpec('Avg CPU', '${totals.avgCpuPercent.toStringAsFixed(1)}%', Icons.memory),
      _CardSpec('Avg Memory', _formatKb(totals.avgMemoryKb), Icons.sd_storage_outlined),
      _CardSpec(
        'Battery',
        totals.batteryDropPercent == 0
            ? '—'
            : totals.batteryDropPercent > 0
                ? '-${totals.batteryDropPercent}%'
                : '+${-totals.batteryDropPercent}%',
        Icons.battery_full,
      ),
      _CardSpec(
        'API calls',
        '${totals.apiCallCount}${totals.apiErrorCount > 0 ? ' (${totals.apiErrorCount} err)' : ''}',
        Icons.cloud_outlined,
      ),
      _CardSpec('Jank', '${(totals.jankRatio * 100).toStringAsFixed(1)}%', Icons.speed_outlined),
      _CardSpec('Time in state', _formatDuration(totals.durationMs), Icons.timer_outlined),
    ];

    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 0.95,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: cards.map((c) => _SummaryCard(spec: c)).toList(),
    );
  }

  static String _formatKb(double kb) {
    if (kb >= 1024) return '${(kb / 1024).toStringAsFixed(1)} MB';
    return '${kb.toStringAsFixed(0)} KB';
  }

  static String _formatDuration(int ms) {
    final d = Duration(milliseconds: ms);
    if (d.inDays > 0) return '${d.inDays}d ${d.inHours % 24}h';
    if (d.inHours > 0) return '${d.inHours}h ${d.inMinutes % 60}m';
    if (d.inMinutes > 0) return '${d.inMinutes}m';
    return '${d.inSeconds}s';
  }
}

class _CardSpec {
  _CardSpec(this.label, this.value, this.icon);
  final String label;
  final String value;
  final IconData icon;
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.spec});
  final _CardSpec spec;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(spec.icon, size: 16, color: theme.colorScheme.primary),
            const SizedBox(height: 4),
            Text(
              spec.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              spec.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}
