import 'pubspec_info.dart';

class const PubspecParser() {
  PubspecInfo parse(String content) {
    String? projectName;
    String? versionLine;

    for (final raw in content.split('\n')) {
      if (_isNested(raw)) continue;
      final line = _stripInlineComment(raw).trim();
      if (line.isEmpty || line.startsWith('#')) continue;

      if (projectName == null && line.startsWith('name:')) {
        projectName = _stripQuotes(line.substring(5).trim());
      } else if (versionLine == null && line.startsWith('version:')) {
        versionLine = _stripQuotes(line.substring(8).trim());
      }
    }

    if (projectName == null || projectName.isEmpty) {
      throw const FormatException(
        'pubspec.yaml is missing a valid name field.',
      );
    }

    if (versionLine == null || versionLine.isEmpty) {
      throw const FormatException(
        'pubspec.yaml is missing a valid version field.',
      );
    }

    final parts = versionLine.split('+');
    final version = parts.first.trim();
    final buildNumber = parts.length > 1 ? parts[1].trim() : null;

    return PubspecInfo(
      buildNumber: buildNumber == null || buildNumber.isEmpty
          ? null
          : buildNumber,
      projectName: projectName,
      version: version,
    );
  }

  /// Replaces the top-level `version:` line or inserts one after `name:`.
  /// Uses the same line rules as [parse] so bump and read stay in sync.
  String bumpVersionLine(
    String content, {
    required String buildNumber,
    required String version,
  }) {
    final newLine = 'version: $version+$buildNumber';
    final lines = content.split('\n');
    var replaced = false;

    for (var i = 0; i < lines.length; i++) {
      final raw = lines[i];
      if (_isNested(raw)) continue;
      final stripped = _stripInlineComment(raw).trim();
      if (!stripped.startsWith('version:')) continue;

      // Keep the line's comment and its CRLF ending.
      final hash = raw.indexOf('#');
      final comment = hash == -1 ? '' : ' ${raw.substring(hash).trimRight()}';
      lines[i] = '$newLine$comment${_lineEnd(raw)}';
      replaced = true;
      break;
    }

    if (!replaced) {
      for (var i = 0; i < lines.length; i++) {
        final raw = lines[i];
        if (_isNested(raw)) continue;
        final stripped = _stripInlineComment(raw).trim();
        if (!stripped.startsWith('name:')) continue;
        lines.insert(i + 1, '$newLine${_lineEnd(raw)}');
        replaced = true;
        break;
      }
    }

    if (!replaced) {
      throw const FormatException(
        'pubspec.yaml is missing a valid version field.',
      );
    }

    return lines.join('\n');
  }

  /// A line inside a block, such as a hosted dependency's `name:` or
  /// `version:`. Only top-level keys describe the app.
  static bool _isNested(String line) =>
      line.startsWith(' ') || line.startsWith('\t');

  static String _lineEnd(String line) => line.endsWith('\r') ? '\r' : '';

  static String _stripInlineComment(String line) {
    final index = line.indexOf('#');
    return index == -1 ? line : line.substring(0, index);
  }

  static String _stripQuotes(String value) {
    if (value.length >= 2) {
      final quote = value[0];
      if ((quote == '"' || quote == "'") && value.endsWith(quote)) {
        return value.substring(1, value.length - 1);
      }
    }
    return value;
  }
}
