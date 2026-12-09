import 'dart:async' show StreamController;
import 'dart:convert' show jsonDecode, jsonEncode;
import 'dart:io' show Directory, File;

import 'package:fluship/features/console/utils/console_line_classifier.dart';
import 'package:fluship/features/console/models/console_line.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:path/path.dart' as p;

import '../pipeline/paths/fluship_workspace_paths.dart';
import '../pipeline/utils/pipeline_utils.dart';

/// Finished runs of each project, newest first.
abstract interface class RunHistoryStore {
  /// The project whose history changed.
  Stream<String> get changes;

  Future<void> save(RunRecord record, List<ConsoleLine> log);
  Future<List<ConsoleLine>> readLog(RunRecord record);

  /// The saved log file of [record], or null when there is none.
  Future<String?> logPath(RunRecord record);
  Future<List<RunRecord>> list(String project);
  Future<void> delete(RunRecord record);
}

/// Keeps each run as `<id>.json` and `<id>.log` in
/// `<workspace>/history/<project>/`. Built files stay in `outputs/`.
final class FileRunHistoryStore(
  final FlushipWorkspacePaths _workspacePaths, {
  final int _keep = 50,
}) implements RunHistoryStore {
  static final _lineBreak = RegExp(r'[\r\n]');
  final _changes = StreamController<String>.broadcast();

  @override
  Stream<String> get changes => _changes.stream;

  @override
  Future<void> save(RunRecord record, List<ConsoleLine> log) async {
    final dir = await _projectDir(record.project);
    if (dir == null) return;
    await dir.create(recursive: true);

    await _logFile(dir, record.id).writeAsString(
      // One stored line per console line: the step ranges in the record
      // count them. A `\r` would split a line when it is read back.
      log.map((line) => line.text.replaceAll(_lineBreak, ' ')).join('\n'),
    );
    await _recordFile(
      dir,
      record.id,
    ).writeAsString(jsonEncode(record.toJson()));

    await _prune(dir);
    _changes.add(record.project);
  }

  @override
  Future<List<RunRecord>> list(String project) async {
    final dir = await _projectDir(project);
    if (dir == null || !await dir.exists()) return const [];

    final records = <RunRecord>[];
    for (final file in await _recordFiles(dir)) {
      try {
        final json = jsonDecode(await file.readAsString());
        records.add(RunRecord.fromJson(json as Map<String, dynamic>));
      } catch (_) {
        // A damaged record should not hide the rest of the history.
      }
    }
    return records..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  }

  @override
  Future<List<ConsoleLine>> readLog(RunRecord record) async {
    final dir = await _projectDir(record.project);
    if (dir == null) return const [];

    final file = _logFile(dir, record.id);
    if (!await file.exists()) return const [];

    return [
      // Split on `\n` only, the way the log was written. Older logs can
      // still hold a `\r` inside a line.
      for (final text in (await file.readAsString()).split('\n'))
        ConsoleLine(
          kind: classifyConsoleLine(text),
          stream: .stdout,
          complete: true,
          text: text,
        ),
    ];
  }

  @override
  Future<String?> logPath(RunRecord record) async {
    final dir = await _projectDir(record.project);
    if (dir == null) return null;

    final file = _logFile(dir, record.id);
    return await file.exists() ? file.path : null;
  }

  @override
  Future<void> delete(RunRecord record) async {
    final dir = await _projectDir(record.project);
    if (dir == null) return;

    await _deleteRun(dir, record.id);
    _changes.add(record.project);
  }

  Future<void> _prune(Directory dir) async {
    final files = await _recordFiles(dir);
    if (files.length <= _keep) return;

    // Ids are start times in milliseconds, so names sort oldest first.
    files.sort((a, b) => a.path.compareTo(b.path));
    for (final file in files.take(files.length - _keep)) {
      await _deleteRun(dir, p.basenameWithoutExtension(file.path));
    }
  }

  Future<void> _deleteRun(Directory dir, String id) async {
    for (final file in [_recordFile(dir, id), _logFile(dir, id)]) {
      if (await file.exists()) await file.delete();
    }
  }

  Future<List<File>> _recordFiles(Directory dir) async => [
    await for (final entity in dir.list())
      if (entity is File && entity.path.endsWith('.json')) entity,
  ];

  Future<Directory?> _projectDir(String project) async {
    final root = await _workspacePaths.resolveRoot();
    if (root.isEmpty) return null;

    return Directory(
      p.join(root, 'history', PipelineUtils.sanitizeProjectFolderName(project)),
    );
  }

  static File _recordFile(Directory dir, String id) =>
      File(p.join(dir.path, '$id.json'));

  static File _logFile(Directory dir, String id) =>
      File(p.join(dir.path, '$id.log'));
}
