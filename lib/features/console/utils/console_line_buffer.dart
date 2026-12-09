import 'package:fluship/services/console/console_limits.dart';

import 'console_line_classifier.dart';
import '../models/console_line.dart';

class const ConsoleLineBuffer._() {
  static List<ConsoleLine> mergeChunk({
    required List<ConsoleLine> lines,
    required ConsoleStream stream,
    required String chunk,
  }) {
    if (chunk.isEmpty) return lines;

    final result = List<ConsoleLine>.from(lines);
    _mergeInto(result, stream: stream, chunk: chunk);
    return result;
  }

  static void mergeChunkInPlace({
    required List<ConsoleLine> lines,
    required ConsoleStream stream,
    required String chunk,
  }) {
    if (chunk.isEmpty) return;
    _mergeInto(lines, stream: stream, chunk: chunk);
  }

  /// Splits [chunk] into lines. Text after the last `\n` stays open, so the
  /// next chunk continues it. One console line per output line keeps the
  /// session cap and truncation working on lines, not on a whole command.
  static void _mergeInto(
    List<ConsoleLine> lines, {
    required ConsoleStream stream,
    required String chunk,
  }) {
    final parts = chunk.split('\n');
    for (final (index, part) in parts.indexed) {
      final endsLine = index < parts.length - 1;
      if (part.isEmpty && !endsLine) continue;
      _appendText(lines, stream: stream, text: part, complete: endsLine);
    }
    trimLinesInPlace(lines);
  }

  static void _appendText(
    List<ConsoleLine> lines, {
    required ConsoleStream stream,
    required bool complete,
    required String text,
  }) {
    if (lines.isNotEmpty &&
        lines.last.stream == stream &&
        !lines.last.complete) {
      final last = lines.last;
      final merged = limitText(last.text + text);
      lines[lines.length - 1] = last.copyWith(
        kind: upgradeConsoleLineKind(
          last.kind,
          classifyConsoleLine(merged, stream),
        ),
        complete: complete,
        text: merged,
      );
      return;
    }

    lines.add(
      ConsoleLine(
        kind: classifyConsoleLine(text, stream),
        text: limitText(text),
        complete: complete,
        stream: stream,
      ),
    );
  }

  static List<ConsoleLine> appendLine({
    required List<ConsoleLine> lines,
    required ConsoleStream stream,
    ConsoleLineKind? kind,
    required String text,
  }) {
    return trimLines([
      ...lines,
      ConsoleLine(
        kind: kind ?? classifyConsoleLine(text, stream),
        complete: true,
        stream: stream,
        text: text,
      ),
    ]);
  }

  static List<ConsoleLine> trimLines(List<ConsoleLine> lines) {
    if (lines.length <= ConsoleLimits.maxLinesPerSession) return lines;
    return lines.sublist(lines.length - ConsoleLimits.maxLinesPerSession);
  }

  static void trimLinesInPlace(List<ConsoleLine> lines) {
    final excess = lines.length - ConsoleLimits.maxLinesPerSession;
    if (excess <= 0) return;
    lines.removeRange(0, excess);
  }

  /// Keeps the end of an over-long line: that is where a failure shows.
  static String limitText(String text) {
    if (text.length <= ConsoleLimits.maxLineLength) return text;
    final tail = text.substring(text.length - ConsoleLimits.maxLineLength);
    return '… [output truncated] $tail';
  }
}
