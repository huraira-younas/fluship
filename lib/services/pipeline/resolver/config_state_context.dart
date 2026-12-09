import 'package:fluship/features/config/bloc/config_bloc.dart';

extension ConfigStateContext on ConfigState {
  String get projectRoot => appInfo.flutterProjectPath ?? '';
  String get buildNumber => appInfo.buildNumber ?? '';
  String get version => appInfo.version ?? '';

  String get gitBranch =>
      preGit.targetBranch ?? postGit.targetBranch ?? 'master';

  /// Git tag for this release, such as `v1.4.2+17`.
  String get releaseTag => 'v$version+$buildNumber';

  String resolveCommitMessage(String? template, {required String fallback}) =>
      (template ?? fallback).replaceAll('{version}', version);
}
