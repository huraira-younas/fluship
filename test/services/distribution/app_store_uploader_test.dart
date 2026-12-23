import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/services/distribution/distribution.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'dart:io';

final class _EndedProcess(final int _code) implements Process {
  @override
  Stream<List<int>> get stdout => const Stream.empty();

  @override
  Stream<List<int>> get stderr => const Stream.empty();

  @override
  IOSink get stdin => throw UnimplementedError();

  @override
  Future<int> get exitCode async => _code;

  @override
  int get pid => 1;

  @override
  bool kill([ProcessSignal signal = .sigterm]) => true;
}

void main() {
  group('ITmsTransporterUploader', () {
    late List<String> startedWith;
    late Directory startedIn;
    late String keyFound;
    late Directory dir;
    late File ipa;
    late File key;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('fluship_uploader_test_');
      ipa = await File(p.join(dir.path, 'Runner.ipa')).writeAsBytes([1]);
      // Named unlike the key ID, as a renamed download would be.
      key = await File(p.join(dir.path, 'shop key.p8')).writeAsString('picked');
    });

    tearDown(() => dir.delete(recursive: true));

    Future<String> upload({int exitCode = 0}) =>
        ITmsTransporterUploader(
          startProcess: (_, arguments, {workingDirectory}) async {
            startedIn = Directory(workingDirectory!);
            startedWith = arguments;
            keyFound = await File(
              p.join(startedIn.path, 'private_keys', 'AuthKey_KEY123.p8'),
            ).readAsString();
            return _EndedProcess(exitCode);
          },
        ).upload(
          appstore: IosConfig(
            apiKeyPath: key.path,
            issuerId: 'issuer',
            apiKeyId: 'KEY123',
            enabled: true,
          ),
          ipaPath: ipa.path,
        );

    test('starts the transporter where it finds the picked key', () async {
      expect(await upload(), 'Runner.ipa');

      expect(keyFound, 'picked');
      expect(startedWith, containsAllInOrder(['-assetFile', ipa.path]));
      expect(startedWith, containsAllInOrder(['-apiKey', 'KEY123']));
      // Not an iTMSTransporter option: it warns and looks elsewhere.
      expect(startedWith, isNot(contains('-apiKeyPath')));
    });

    for (final (exitCode, outcome) in [(0, completes), (1, throwsStateError)]) {
      test(
        'drops its folder and keeps the key on exit code $exitCode',
        () async {
          await expectLater(upload(exitCode: exitCode), outcome);

          expect(await startedIn.exists(), isFalse);
          expect(await key.readAsString(), 'picked');
        },
      );
    }
  }, skip: Platform.isMacOS ? null : 'App Store upload requires macOS');
}
