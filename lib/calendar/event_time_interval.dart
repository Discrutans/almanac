import '../core/ui/almanac_time_field.dart';

/// Одно окно времени в пределах дня (HH:mm).
class EventTimeInterval {
  const EventTimeInterval({required this.startTime, required this.endTime});

  final String startTime;
  final String endTime;

  Map<String, dynamic> toJson() => {
    'startTime': startTime,
    'endTime': endTime,
  };

  factory EventTimeInterval.fromJson(Map<String, dynamic> json) {
    return EventTimeInterval(
      startTime: json['startTime'] as String? ?? '',
      endTime: json['endTime'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EventTimeInterval &&
        other.startTime == startTime &&
        other.endTime == endTime;
  }

  @override
  int get hashCode => Object.hash(startTime, endTime);
}

List<EventTimeInterval> eventTimeWindows({
  required String startTime,
  required String endTime,
  List<EventTimeInterval> extraIntervals = const [],
}) {
  return [
    EventTimeInterval(startTime: startTime, endTime: endTime),
    ...extraIntervals,
  ];
}

int? intervalStartMinutes(EventTimeInterval interval) {
  final parsed = parseAlmanacTime(interval.startTime);
  if (parsed == null) return null;
  return parsed.hour * 60 + parsed.minute;
}

int? intervalEndMinutes(EventTimeInterval interval, {required int startMinutes}) {
  final parsed = parseAlmanacTime(interval.endTime);
  if (parsed == null) return null;
  var end = parsed.hour * 60 + parsed.minute;
  if (end <= startMinutes) end += 24 * 60;
  return end;
}

int intervalDurationMinutes(EventTimeInterval interval) {
  final start = intervalStartMinutes(interval);
  if (start == null) return 0;
  final end = intervalEndMinutes(interval, startMinutes: start);
  if (end == null) return 0;
  return end - start;
}

String formatTimeInterval(EventTimeInterval interval) {
  if (interval.endTime.trim().isEmpty) return interval.startTime;
  return '${interval.startTime}–${interval.endTime}';
}

String formatTimeWindows(Iterable<EventTimeInterval> windows) {
  final parts = [
    for (final window in windows) formatTimeInterval(window),
  ].where((part) => part.trim().isNotEmpty);
  return parts.join(', ');
}

List<EventTimeInterval> extraIntervalsFromJson(Object? raw) {
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item is Map)
        EventTimeInterval.fromJson(Map<String, dynamic>.from(item)),
  ];
}

List<Map<String, dynamic>> extraIntervalsToJson(
  List<EventTimeInterval> intervals,
) {
  return [for (final interval in intervals) interval.toJson()];
}

/// Собирает первое окно + extras; extras с пустым началом отбрасываются.
({
  String startTime,
  String endTime,
  List<EventTimeInterval> extraIntervals,
})
splitTimeWindows(List<EventTimeInterval> windows) {
  if (windows.isEmpty) {
    return (startTime: '', endTime: '', extraIntervals: const []);
  }
  return (
    startTime: windows.first.startTime,
    endTime: windows.first.endTime,
    extraIntervals: [
      for (final window in windows.skip(1))
        if (window.startTime.trim().isNotEmpty) window,
    ],
  );
}
