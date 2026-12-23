import 'package:fluship/core/host_platform.dart';

import 'package:fluship/features/config/bloc/config_context.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_toggle_chip.dart';
import 'package:fluship/shared/models/android_config.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fluship/shared/widgets/app_section.dart';

import '../widgets/release_grid.dart';
import '../widgets/release_tile.dart';

class const ReleaseBuildSection({required final ConfigState state, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final android = state.android;
    final ios = state.ios;

    return AppSection(
      subtitle: 'Pick the platforms and the files to build.',
      title: 'Build',
      number: 2,
      children: [
        ReleaseGrid(
          children: [
            ReleaseTile(
              onChanged: (on) => context.updateConfig(
                context.config.android.copyWith(enabled: on),
              ),
              subtitle: 'For Google Play and your testers.',
              value: android.enabled,
              title: 'Android',
              badge: 'AN',
              children: [
                ReleaseChips(
                  children: [
                    AppToggleChip(
                      onChanged: (on) => context.updateConfig(
                        context.config.android.copyWith(buildAab: on),
                      ),
                      selected: android.buildAab,
                      label: 'App Bundle (AAB)',
                    ),
                    for (final (type, label) in const [
                      (AndroidBuildType.apk, 'APK'),
                      (AndroidBuildType.splits, 'Split APKs'),
                    ])
                      AppToggleChip(
                        onChanged: (on) => context.updateConfig(
                          context.config.android.copyWith(
                            clearBuildType: !on,
                            buildType: type,
                          ),
                        ),
                        selected: android.buildType == type,
                        label: label,
                      ),
                  ],
                ),
              ],
            ),
            if (HostPlatform.isMacOS)
              ReleaseTile(
                onChanged: (on) => context.updateConfig(
                  context.config.ios.copyWith(enabled: on),
                ),
                subtitle: 'A signed IPA for TestFlight.',
                value: ios.enabled,
                title: 'iOS',
                badge: 'iOS',
                children: [
                  ReleaseChips(
                    children: [
                      AppToggleChip(
                        onChanged: (on) => context.updateConfig(
                          context.config.ios.copyWith(buildIpa: on),
                        ),
                        selected: ios.buildIpa,
                        label: 'IPA',
                      ),
                      AppToggleChip(
                        onChanged: (on) => context.updateConfig(
                          context.config.ios.copyWith(swiftPackages: on),
                        ),
                        selected: ios.swiftPackages,
                        label: 'Swift packages',
                      ),
                    ],
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
