import '../models/aggregate_report.dart';

/// Floors [dt] down to the start of the bucket it belongs to for [period].
DateTime floorToBucket(DateTime dt, AggregationPeriod period) {
  switch (period) {
    case AggregationPeriod.hourly:
      return DateTime(dt.year, dt.month, dt.day, dt.hour);
    case AggregationPeriod.daily:
      return DateTime(dt.year, dt.month, dt.day);
    case AggregationPeriod.weekly:
      final day = DateTime(dt.year, dt.month, dt.day);
      // ISO week: Monday is the first day.
      final sinceMonday = day.weekday - DateTime.monday;
      return day.subtract(Duration(days: sinceMonday));
    case AggregationPeriod.monthly:
      return DateTime(dt.year, dt.month);
  }
}

/// Returns the exclusive end of the bucket that starts at [bucketStart].
DateTime nextBucketStart(DateTime bucketStart, AggregationPeriod period) {
  switch (period) {
    case AggregationPeriod.hourly:
      return bucketStart.add(const Duration(hours: 1));
    case AggregationPeriod.daily:
      return DateTime(bucketStart.year, bucketStart.month, bucketStart.day + 1);
    case AggregationPeriod.weekly:
      return bucketStart.add(const Duration(days: 7));
    case AggregationPeriod.monthly:
      return DateTime(bucketStart.year, bucketStart.month + 1);
  }
}

/// Splits a [start, end) time span into one or more (bucketStart, overlapMs)
/// pairs, one per bucket the span crosses. Used to attribute lifecycle-state
/// duration (which can span many buckets) to each bucket correctly.
List<MapEntry<DateTime, int>> splitSpanAcrossBuckets(
  DateTime start,
  DateTime end,
  AggregationPeriod period,
) {
  final result = <MapEntry<DateTime, int>>[];
  if (!end.isAfter(start)) return result;
  var cursor = start;
  while (cursor.isBefore(end)) {
    final bucketStart = floorToBucket(cursor, period);
    final bucketEnd = nextBucketStart(bucketStart, period);
    final segmentEnd = end.isBefore(bucketEnd) ? end : bucketEnd;
    result.add(MapEntry(bucketStart, segmentEnd.difference(cursor).inMilliseconds));
    cursor = segmentEnd;
  }
  return result;
}
