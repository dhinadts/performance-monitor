import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/api_call_record.dart';

class RecentApiCallsList extends StatelessWidget {
  const RecentApiCallsList({super.key, required this.calls});

  final List<ApiCallRecord> calls;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Recent API calls', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            if (calls.isEmpty)
              const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('No API calls recorded yet'))
            else
              ...calls.take(20).map((c) => _ApiCallTile(call: c)),
          ],
        ),
      ),
    );
  }
}

class _ApiCallTile extends StatelessWidget {
  const _ApiCallTile({required this.call});
  final ApiCallRecord call;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = call.isError ? theme.colorScheme.error : Colors.green.shade600;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(4)),
            child: Text(
              call.statusCode < 0 ? 'ERR' : '${call.statusCode}',
              style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text('${call.method} ${call.url}', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
          ),
          const SizedBox(width: 8),
          Text('${call.durationMs}ms', style: theme.textTheme.bodySmall),
          const SizedBox(width: 8),
          Text(DateFormat.Hms().format(call.timestamp), style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
        ],
      ),
    );
  }
}
