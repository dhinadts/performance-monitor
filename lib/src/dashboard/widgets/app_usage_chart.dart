import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/app_usage_sample.dart';

/// Bar chart of one app's captured foreground-time snapshots (see
/// [PerformanceMonitor.refreshAppUsage]) — the OS-legitimate substitute for
/// per-app CPU shown for apps other than the one this SDK is embedded in.
class AppUsageChart extends StatelessWidget {
  const AppUsageChart({super.key, required this.samples});

  final List<AppUsageSample> samples;

  @override
  Widget build(BuildContext context) {
    if (samples.isEmpty) {
      return const SizedBox(
        height: 120,
        child: Center(child: Text('No usage snapshots captured yet for this app.')),
      );
    }

    final minutesByBar = [for (final s in samples) s.totalForegroundMs / 60000];
    final maxMinutes = minutesByBar.reduce((a, b) => a > b ? a : b);

    return SizedBox(
      height: 160,
      child: BarChart(
        BarChartData(
          maxY: (maxMinutes <= 0 ? 1 : maxMinutes) * 1.2,
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 36,
                getTitlesWidget: (value, meta) => Text('${value.toInt()}m', style: const TextStyle(fontSize: 10)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                interval: (samples.length / 4).clamp(1, double.infinity).floorToDouble(),
                getTitlesWidget: (value, meta) {
                  final i = value.toInt();
                  if (i < 0 || i >= samples.length) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(DateFormat.Md().add_Hm().format(samples[i].capturedAt),
                        style: const TextStyle(fontSize: 9)),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < samples.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: minutesByBar[i],
                    color: Theme.of(context).colorScheme.primary,
                    width: 12,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
