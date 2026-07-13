import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../models/app_lifecycle_state_bucket.dart';
import '../dashboard_data.dart';

const Map<AppStateBucket, Color> stateColors = {
  AppStateBucket.foreground: Color(0xFF3B82F6),
  AppStateBucket.background: Color(0xFFF59E0B),
  AppStateBucket.terminated: Color(0xFF9CA3AF),
};

/// Pie chart of how much wall-clock time was spent in each app state across
/// the current range.
class StateBreakdownChart extends StatelessWidget {
  const StateBreakdownChart({super.key, required this.totalsByState});

  final Map<AppStateBucket, StateTotals> totalsByState;

  @override
  Widget build(BuildContext context) {
    final totalMs = totalsByState.values.fold<int>(0, (sum, t) => sum + t.durationMs);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Time by state', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 12),
            SizedBox(
              height: 160,
              child: totalMs == 0
                  ? const Center(child: Text('No lifecycle data yet'))
                  : Row(
                      children: [
                        Expanded(
                          child: PieChart(
                            PieChartData(
                              sectionsSpace: 2,
                              centerSpaceRadius: 32,
                              sections: [
                                for (final state in AppStateBucket.values)
                                  if ((totalsByState[state]?.durationMs ?? 0) > 0)
                                    PieChartSectionData(
                                      value: totalsByState[state]!.durationMs.toDouble(),
                                      color: stateColors[state],
                                      title: '',
                                      radius: 40,
                                    ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final state in AppStateBucket.values) _legendRow(context, state, totalMs),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _legendRow(BuildContext context, AppStateBucket state, int totalMs) {
    final ms = totalsByState[state]?.durationMs ?? 0;
    final pct = totalMs == 0 ? 0 : (ms / totalMs) * 100;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: stateColors[state], shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text('${state.label} · ${pct.toStringAsFixed(0)}%', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
