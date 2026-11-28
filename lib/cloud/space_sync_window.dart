import 'package:flutter/material.dart';

/// Окно облачного синка: текущий месяц ± [months] (по умолчанию 2).
/// С подпиской вызывающий передаёт 12.
DateTimeRange spaceSyncWindow(DateTime now, {int months = 2}) {
  final local = now.toLocal();
  final start = DateTime(local.year, local.month - months, 1);
  final end = DateTime(local.year, local.month + months + 1, 1);
  return DateTimeRange(start: start, end: end);
}

bool eventOverlapsSyncWindow({
  required DateTime start,
  required DateTime end,
  required DateTimeRange window,
}) {
  return end.isAfter(window.start) && start.isBefore(window.end);
}
