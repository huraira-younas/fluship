import 'package:fluship/core/host_platform.dart';
import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/services/pipeline/pipeline.dart';
import 'package:fluship/shared/models/base_config.dart';

/// A file the release builds.
enum ReleaseBuild(final String label, final PipelineStepId step) {
  aab('AAB', .buildAab),
  apk('APK', .buildApk),
  ipa('IPA', .buildIpa);

  /// File extension of the built file, such as `.apk`.
  String get extension => '.$name';

  bool isOn(ConfigState state) => switch (this) {
    .aab => state.android.enabled && state.android.buildAab,
    .apk => state.android.enabled && state.android.buildType != null,
    .ipa => state.ios.enabled && state.ios.buildIpa,
  };

  /// Config that turns this build on, platform included.
  BaseConfig enable(ConfigState state) => switch (this) {
    .aab => state.android.copyWith(enabled: true, buildAab: true),
    .apk => state.android.copyWith(
      buildType: state.android.buildType ?? .apk,
      enabled: true,
    ),
    .ipa => state.ios.copyWith(enabled: true, buildIpa: true),
  };
}

/// Where a release goes after it is built, or who hears about it.
enum ReleaseChannel(
  final String label,
  final String abbr,
  final String description,
  final PipelineStepId? step,
) {
  play(
    'Google Play',
    'GP',
    'Uploads the App Bundle to a Play track.',
    .distPlay,
  ),
  testFlight(
    'TestFlight',
    'TF',
    'Uploads the IPA for testers and App Review.',
    .distAppStore,
  ),
  drive(
    'Google Drive',
    'GD',
    'Uploads the APK and shares it with your testers.',
    .distDrive,
  ),
  email(
    'Email report',
    'GM',
    'Sends an HTML summary, even when a release fails.',
    .report,
  ),
  whatsapp(
    'WhatsApp summary',
    'WA',
    'Sends the step summary and logs to your agent chat.',
    .whatsapp,
  ),
  slack('Slack', 'SL', 'Posts the Drive link to your Slack workflow.', null);

  static const stores = [play, testFlight, drive];
  static const notifiers = [email, whatsapp, slack];

  /// TestFlight uploads need Xcode, so they only run on macOS.
  bool get isAvailable => this != .testFlight || HostPlatform.isMacOS;

  /// The build this channel uploads.
  ReleaseBuild? get needs => switch (this) {
    .play => .aab,
    .testFlight => .ipa,
    .drive => .apk,
    .email || .whatsapp || .slack => null,
  };

  /// The handler that sends to this channel. Slack has none of its own: the
  /// Drive upload posts to it.
  DistributionStepKind? get kind => switch (this) {
    .play => .playStore,
    .testFlight => .appStore,
    .drive => .drive,
    .email => .report,
    .whatsapp => .whatsapp,
    .slack => null,
  };

  bool isConnected(DistributionConfigModel dist) => switch (this) {
    .play => dist.canSendToPlayStore,
    .testFlight => dist.canSendToAppStore,
    .drive => dist.canSendToDrive,
    .email => dist.canSendBuildReport,
    .whatsapp => dist.canSendToWhatsApp,
    .slack => dist.canSendToSlack,
  };

  bool isOn(DistributionConfigModel dist) =>
      dist.enabled &&
      switch (this) {
        .play => dist.playstore?.distribution != null,
        .testFlight => dist.appstore?.enabled ?? false,
        .drive => dist.driveConfig?.enabled ?? false,
        .email => dist.reportRecipient?.buildReport ?? false,
        .whatsapp => dist.whatsappConfig?.enabled ?? false,
        .slack => dist.slackConfig?.enabled ?? false,
      };

  /// Whether this channel takes part in the release as configured.
  bool isActive(ConfigState state) {
    final dist = state.distribution;
    if (!isAvailable || !isConnected(dist) || !isOn(dist)) return false;
    if (this == .slack) return ReleaseChannel.drive.isActive(state);
    return needs?.isOn(state) ?? true;
  }

  DistributionConfigModel toggled(DistributionConfigModel dist, bool on) {
    final next = switch (this) {
      .play => dist.copyWith(
        playstore: (dist.playstore ?? const GooglePlayConsoleConfig()).copyWith(
          distribution: on ? dist.playstore?.distribution ?? .internal : null,
          clearDistribution: !on,
        ),
      ),
      .testFlight => dist.copyWith(
        appstore: (dist.appstore ?? const IosConfig()).copyWith(enabled: on),
      ),
      .drive => dist.copyWith(
        driveConfig: (dist.driveConfig ?? const GoogleDriveConfig()).copyWith(
          enabled: on,
        ),
      ),
      .email => dist.copyWith(
        reportRecipient: (dist.reportRecipient ?? const ReportRecipientConfig())
            .copyWith(buildReport: on),
      ),
      .whatsapp => dist.copyWith(
        whatsappConfig: (dist.whatsappConfig ?? const WhatsAppConfig())
            .copyWith(enabled: on),
      ),
      .slack => dist.copyWith(
        slackConfig: (dist.slackConfig ?? const SlackConfig()).copyWith(
          enabled: on,
        ),
      ),
    };
    return on ? next.copyWith(enabled: true) : next;
  }
}
