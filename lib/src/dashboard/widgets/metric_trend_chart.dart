import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/aggregate_report.dart';
import '../../models/app_lifecycle_state_bucket.dart';

enum TrendMetric { cpu, memory, apiDuration, jankRatio }

extension on TrendMetric {
  String get label {
    switch (this) {
      case TrendMetric.cpu:
        return 'Avg CPU %';
      case TrendMetric.memory:
        return 'Avg Memory (KB)';
      case TrendMetric.apiDuration:
        return 'Avg API duration (ms)';
      case TrendMetric.jankRatio:
        return 'Janky frame %';
    }
  }
}

/// Line chart of one metric across every bucket in the current range, for
/// the foreground state (the only state where UI/API activity is dense
/// enough to be visually meaningful bucket-to-bucket).
class MetricTrendChart extends StatefulWidget {
  const MetricTrendChart({super.key, required this.reports, required this.period});

  final List<AggregateReport> reports;
  final AggregationPeriod period;

  @override
  State<MetricTrendChart> createState() => _MetricTrendChartState();
}

class _MetricTrendChartState extends State<MetricTrendChart> {
  TrendMetric _metric = TrendMetric.cpu;

  @override
  Widget build(BuildContext context) {
    final rows = widget.reports.where((r) => r.state == AppStateBucket.foreground).toList()
      ..sort((a, b) => a.bucketStart.compareTo(b.bucketStart));

    final spots = <FlSpot>[
      for (var i = 0; i < rows.length; i++) FlSpot(i.toDouble(), _valueFor(rows[i])),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Foreground trend', style: Theme.of(context).textTheme.titleSmall),
                DropdownButton<TrendMetric>(
                  value: _metric,
                  underline: const SizedBox.shrink(),
                  items: TrendMetric.values
                      .map((m) => DropdownMenuItem(value: m, child: Text(m.label, style: const TextStyle(fontSize: 12))))
                      .toList(),
                  onChanged: (m) => setState(() => _metric = m!),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 180,
              child: rows.isEmpty
                  ? const Center(child: Text('No foreground data in this range yet'))
                  : LineChart(
                      LineChartData(
                        gridData: const FlGridData(show: true, drawVerticalLine: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40)),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 28,
                              interval: (rows.length / 4).clamp(1, double.infinity).floorToDouble(),
                              getTitlesWidget: (value, meta) {
                                final i = value.toInt();
                                if (i < 0 || i >= rows.length) return const SizedBox.shrink();
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(_formatBucketLabel(rows[i].bucketStart, widget.period),
                                      style: const TextStyle(fontSize: 10)),
                                );
                              },
                            ),
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        lineBarsData: [
                          LineChartBarData(
                            spots: spots,
                            isCurved: true,
                            barWidth: 2,
                            dotData: const FlDotData(show: false),
                            color: Theme.of(context).colorScheme.primary,
                            belowBarData: BarAreaData(
                              show: true,
                              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  double _valueFor(AggregateReport r) {
    switch (_metric) {
      case TrendMetric.cpu:
        return r.avgCpuPercent;
      case TrendMetric.memory:
        return r.avgMemoryKb;
      case TrendMetric.apiDuration:
        return r.avgApiDurationMs;
      case TrendMetric.jankRatio:
        return r.jankRatio * 100;
    }
  }

  static String _formatBucketLabel(DateTime dt, AggregationPeriod period) {
    switch (period) {
      case AggregationPeriod.hourly:
        return DateFormat.Hm().format(dt);
      case AggregationPeriod.daily:
        return DateFormat.Md().format(dt);
      case AggregationPeriod.weekly:
        return DateFormat.Md().format(dt);
      case AggregationPeriod.monthly:
        return DateFormat.MMM().format(dt);
    }
  }
}
