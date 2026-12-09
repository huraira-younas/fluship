import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:path/path.dart' as p;

import 'dart:async' show TimeoutException;
import 'dart:convert' show LineSplitter, Utf8Decoder;
import 'dart:io' show File, Process;

import '../contracts/distribution_logger.dart';
import '../models/distribution_result.dart';
import 'transporter_progress.dart';

typedef TransporterLine = void Function(String line, int? percent);
typedef TransporterStarter = Future<Process> Function(
  String executable,
  List<String> arguments,
);

abstract interface class AppStoreUploader {
  Future<String> upload({
    required IosConfig appstore,
    DistributionLogger? logger,
    required String ipaPath,
    TransporterLine? onLine,
  });
}

class const ITmsTransporterUploader({
  final TransporterStarter? startProcess,

  /// Longest an upload may take before iTMSTransporter is stopped. An upload
  /// step can't be cancelled, so a stuck transporter must end on its own.
  final Duration timeout = const Duration(minutes: 60),
}) implements AppStoreUploader {
  /// Lines iTMSTransporter prints when the package was rejected, which it
  /// can do while still exiting with 0.
  static final _rejected = RegExp(
    r'ERROR ITMS-|package\(s\) were not uploaded',
    caseSensitive: false,
  );

  @override
  Future<String> upload({
    required IosConfig appstore,
    DistributionLogger? logger,
    required String ipaPath,
    TransporterLine? onLine,
  }) async {
    final args = await _validatedArgs(appstore: appstore, ipaPath: ipaPath);
    return _streamToCompletion(
      args: args,
      logger: logger,
      ipaPath: ipaPath,
      onLine: onLine,
    );
  }

  Future<List<String>> _validatedArgs({
    required IosConfig appstore,
    required String ipaPath,
  }) async {
    final apiKeyPath = appstore.apiKeyPath?.trim() ?? '';
    final issuerId = appstore.issuerId?.trim() ?? '';
    final apiKeyId = appstore.apiKeyId?.trim() ?? '';

    if (issuerId.isEmpty || apiKeyId.isEmpty || apiKeyPath.isEmpty) {
      throw StateError('App Store Connect credentials are incomplete.');
    }

    final keyFile = File(apiKeyPath);
    if (!await keyFile.exists()) {
      throw StateError('Auth key file not found at $apiKeyPath.');
    }

    final ipaFile = File(ipaPath);
    if (!await ipaFile.exists()) {
      throw StateError('IPA file not found at $ipaPath.');
    }

    return [
      'iTMSTransporter',
      '-m',
      'upload',
      '-assetFile',
      ipaPath,
      '-apiKey',
      apiKeyId,
      '-apiIssuer',
      issuerId,
      '-apiKeyPath',
      apiKeyPath,
      '-v',
      'eXtreme',
    ];
  }

  Future<String> _streamToCompletion({
    required List<String> args,
    required String ipaPath,
    DistributionLogger? logger,
    TransporterLine? onLine,
  }) async {
    final starter = startProcess ?? Process.start;
    final process = await starter('xcrun', args);
    final stdoutTail = <String>[];
    final stderrTail = <String>[];
    final errors = <String>[];

    Future<void> absorb(Stream<List<int>> stream, List<String> tail) async {
      await for (final line
          in stream
              .transform(const Utf8Decoder(allowMalformed: true))
              .transform(const LineSplitter())) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;
        _keepTail(tail, trimmed);
        if (_rejected.hasMatch(trimmed) && errors.length < 5) {
          errors.add(trimmed);
        }

        final percent = parseTransporterPercent(trimmed);
        onLine?.call(trimmed, percent);
        if (logger == null ||
            percent != null ||
            !isTransporterLogLine(trimmed)) {
          continue;
        }
        await logger.logLine(DistributionResult.success('$trimmed\n'));
      }
    }

    try {
      final int exitCode;
      try {
        exitCode = await () async {
          await Future.wait([
            absorb(process.stdout, stdoutTail),
            absorb(process.stderr, stderrTail),
          ]);
          return process.exitCode;
        }().timeout(timeout);
      } on TimeoutException {
        throw StateError(
          'iTMSTransporter did not finish within ${timeout.inMinutes} '
          'minutes and was stopped.',
        );
      }
      if (exitCode == 0 && errors.isNotEmpty) {
        throw StateError(errors.join('\n'));
      }
      if (exitCode != 0) {
        throw StateError(
          _failureDetail(
            stderrTail.join('\n'),
            stdoutTail.join('\n'),
            exitCode,
          ),
        );
      }
      return p.basename(ipaPath);
    } finally {
      process.kill();
    }
  }

  String _failureDetail(String stderrText, String stdoutText, int exitCode) {
    final stderr = _trimOutput(stderrText);
    final stdout = _trimOutput(stdoutText);
    final detail = stderr.isNotEmpty ? stderr : stdout;
    return detail.isEmpty
        ? 'iTMSTransporter exited with code $exitCode.'
        : detail;
  }

  void _keepTail(List<String> tail, String line) {
    if (isTransporterNoise(line)) return;
    tail.add(line);
    if (tail.length > 8) tail.removeAt(0);
  }

  String _trimOutput(String value) {
    final lines = value
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (lines.isEmpty) return '';
    if (lines.length <= 5) return lines.join('\n');
    return '${lines.take(5).join('\n')}\n…';
  }
}
