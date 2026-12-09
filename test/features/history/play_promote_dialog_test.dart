import 'package:fluship/services/distribution/play_store/play_track_service.dart';
import 'package:fluship/services/project_service.dart/project_profiles_store.dart';
import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/features/history/widgets/play_promote_dialog.dart';
import 'package:fluship/services/distribution/play_store/play_edit.dart';
import 'package:fluship/core/app_theme/mappers/app_theme_data_mapper.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:fluship/core/app_theme/presets/accent_preset.dart';
import 'package:fluship/core/app_theme/models/app_themes.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/core/shared_prefs/shared_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:fluship/di/locator.dart';

void main() {
  late ConfigBloc config;
  late _FakeTracks tracks;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SharedPrefs.i.init();
    config = ConfigBloc(ProjectProfilesStore())
      ..add(
        const UpdateConfig(
          config: DistributionConfigModel(
            playstore: GooglePlayConsoleConfig(
              saJsonPath: '/keys/play.json',
              packageName: 'com.shop',
            ),
          ),
        ),
      );
    tracks = _FakeTracks();
    getIt.registerSingleton<PlayTrackService>(tracks);
  });

  tearDown(() async {
    await getIt.reset();
    await config.close();
  });

  final run = RunRecord(
    finishedAt: DateTime(2026),
    startedAt: DateTime(2026),
    status: .completed,
    buildNumber: '17',
    version: '1.4.2',
    appName: 'shop',
    project: 'shop',
    branch: 'main',
    summary: '',
    steps: const [],
    id: '1',
  );

  testWidgets('suggests the next track and sends a staged rollout', (
    tester,
  ) async {
    // The app provides ConfigBloc above MaterialApp, so dialogs see it.
    await tester.pumpWidget(
      BlocProvider.value(
        value: config,
        child: MaterialApp(
          theme: const AccentPreset(AppThemes.defaultTheme).darkTheme
              .toThemeData(brightness: .dark),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => PlayPromoteDialog.show(context, run),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Now on: Open testing (completed)'), findsOneWidget);
    expect(find.text('Release to Production'), findsOneWidget);

    await tester.tap(find.text('5%'));
    await tester.pump();
    await tester.tap(find.text('Release to Production'));
    await tester.pumpAndSettle();

    expect(tracks.released, (
      track: PlayTrack.production,
      fraction: 0.05,
      versionCode: 17,
    ));
    expect(find.byType(AlertDialog), findsNothing);
  });

  test('a share under 100% is an in-progress release', () {
    final staged = PlayEdit.release(versionCode: 17, fraction: 0.2);
    expect(staged.status, 'inProgress');
    expect(staged.userFraction, 0.2);

    final full = PlayEdit.release(versionCode: 17, notes: ' ');
    expect(full.status, 'completed');
    expect(full.userFraction, isNull);
    expect(full.releaseNotes, isNull);
  });
}

class _FakeTracks implements PlayTrackService {
  ({PlayTrack track, double fraction, int versionCode})? released;

  @override
  Future<List<PlayPlacement>> placements({
    required String packageName,
    required String saJsonPath,
    required int versionCode,
  }) async => [(track: PlayTrack.beta, status: 'completed', fraction: null)];

  @override
  Future<void> release({
    required String packageName,
    required String saJsonPath,
    required PlayTrack track,
    required int versionCode,
    double fraction = 1,
    String? notes,
  }) async =>
      released = (track: track, fraction: fraction, versionCode: versionCode);
}
