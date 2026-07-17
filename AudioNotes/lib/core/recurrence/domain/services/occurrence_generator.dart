import 'package:flutter/material.dart' show DateTimeRange;

import '../../../../features/tasks/domain/entities/task.dart';

abstract class OccurrenceGenerator {
  /// Returns all occurrence datetimes for [task] within [range].
  /// Only master recurring tasks produce output — occurrence tasks and
  /// non-recurring tasks return an empty list.
  List<DateTime> generate(Task task, DateTimeRange range);

  /// Returns the next occurrence after [after] (defaults to now).
  /// Returns null when the series has ended or the task is not recurring.
  DateTime? next(Task task, {DateTime? after});
}
