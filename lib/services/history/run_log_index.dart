import 'package:fluship/features/console/models/console_line.dart';

/// Finds which lines of a run log each step wrote.
abstract final class RunLogIndex {
  /// For each step, the range `[start, end)` of [lines] it wrote, found from
  /// [endMarks]: the line logged when that step ended, or null for a step that
  /// never ran. A step whose end line was trimmed from the log gets null.
  static List<({int start, int end})?> ranges(
    List<ConsoleLine> lines,
    List<String?> endMarks,
  ) {
    final ranges = <({int start, int end})?>[];
    var cursor = 0;

    for (final mark in endMarks) {
      final end = mark == null
          ? -1
          : lines.indexWhere((line) => line.text == mark, cursor);
      if (end < 0) {
        ranges.add(null);
        continue;
      }
      ranges.add((start: cursor, end: end + 1));
      cursor = end + 1;
    }

    return ranges;
  }
}
