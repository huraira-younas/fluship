import 'package:fluship/features/settings/widgets/project_switcher_sheet.dart';
import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/features/pipeline/widgets/pipeline_status_style.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/features/pipeline/bloc/pipeline_bloc.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_status_pill.dart';
import 'package:fluship/shared/widgets/project_icon.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_toast.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fluship/features/history/bloc/history_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'navigator_cubit.dart';

/// How the shell lays out navigation for the window width.
enum ShellMode {
  sidebar,
  rail,
  topBar;

  static ShellMode forWidth(double width) => switch (width) {
    < 900 => .topBar,
    < 1180 => .rail,
    _ => .sidebar,
  };

  bool get isCompact => this != .sidebar;
}

/// Navigation that stays in place while the page beside or below it scrolls.
class const AppSidebar({required final ShellMode mode, super.key})
    extends StatelessWidget {
  static const _sidebarWidth = 248.0;
  static const _railWidth = 72.0;

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final selected = context.watch<NavigatorCubit>().state;

    final nav = [
      for (final tab in LayoutTabs.values)
        _NavItem(tab: tab, selected: tab == selected, compact: mode.isCompact),
    ];

    if (mode == .topBar) {
      return Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: ft.colors.cardBorder)),
          color: Color.lerp(ft.colors.bg, ft.colors.cardBg, 0.5),
        ),
        padding: .symmetric(horizontal: ft.spacing.md, vertical: 8),
        child: SafeArea(
          bottom: false,
          child: Row(
            spacing: ft.spacing.sm,
            children: [
              const _Brand(compact: true),
              const _ProjectButton(compact: true),
              const Spacer(),
              ...nav,
            ],
          ),
        ),
      );
    }

    return Container(
      width: mode == .rail ? _railWidth : _sidebarWidth,
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: ft.colors.cardBorder)),
        color: Color.lerp(ft.colors.bg, ft.colors.cardBg, 0.5),
      ),
      child: SafeArea(
        right: false,
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                crossAxisAlignment: .stretch,
                spacing: ft.spacing.lg,
                children: [
                  _Brand(compact: mode.isCompact),
                  _ProjectButton(compact: mode.isCompact),
                  Column(
                    crossAxisAlignment: .stretch,
                    spacing: 3,
                    children: nav,
                  ),
                  const Spacer(),
                  if (!mode.isCompact) ...const [
                    _IntegrationsCard(),
                    _Footer(),
                  ],
                ],
              ).padSym(h: mode.isCompact ? 10 : 12, v: ft.spacing.md),
            ),
          ],
        ),
      ),
    );
  }
}

class const _Brand({required final bool compact}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final mark = ClipRRect(
      borderRadius: .circular(8),
      child: Image.asset(
        semanticLabel: 'Fluship',
        'assets/app_logo.png',
        cacheWidth: 96,
        height: 30,
        width: 30,
      ),
    );

    if (compact) return mark;

    return Row(
      spacing: 10,
      children: [
        mark,
        const AppText.title('Fluship', weight: .w700),
      ],
    ).padSym(h: 6);
  }
}

class const _ProjectButton({required final bool compact})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;

    return BlocSelector<
      ConfigBloc,
      ConfigState,
      ({String? name, String detail, String? icon})
    >(
      selector: (state) => (
        name: switch (state.activeProject) {
          final project? => state.appInfo.displayName(project),
          null => null,
        },
        detail: state.appInfo.detail,
        icon: state.appInfo.appIconPath,
      ),
      builder: (context, project) {
        final name = project.name;
        final avatar = name == null
            ? Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  borderRadius: .circular(8),
                  color: colors.cardBorder,
                ),
                child: Icon(Icons.add_rounded, size: 18, color: colors.textDim),
              )
            : ProjectIcon(iconPath: project.icon, name: name, size: 32);

        void onTap() => name == null
            ? context.openSettings()
            : ProjectSwitcherSheet.pickAndSwitch(context);

        if (compact) {
          return Tooltip(
            message: name ?? 'Add a Flutter project',
            child: InkWell(
              borderRadius: .circular(8),
              onTap: onTap,
              child: avatar,
            ),
          );
        }

        return Material(
          color: Colors.transparent,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: colors.cardBorder),
            borderRadius: .circular(ft.radius.btn),
          ),
          child: InkWell(
            borderRadius: .circular(ft.radius.btn),
            onTap: onTap,
            child: Row(
              spacing: 10,
              children: [
                avatar,
                Column(
                  crossAxisAlignment: .start,
                  children: [
                    AppText(
                      name ?? 'No project',
                      overflow: .ellipsis,
                      weight: .w600,
                      maxLines: 1,
                    ),
                    AppText(
                      name == null ? 'Add a Flutter project' : project.detail,
                      color: colors.textDim,
                      overflow: .ellipsis,
                      variant: .custom,
                      size: .caption,
                      maxLines: 1,
                    ),
                  ],
                ).expanded(),
                Icon(
                  Icons.unfold_more_rounded,
                  size: 16,
                  color: colors.textDim,
                ),
              ],
            ).padAll(8),
          ),
        );
      },
    );
  }
}

class const _NavItem({
  required final LayoutTabs tab,
  required final bool selected,
  required final bool compact,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;
    final foreground = selected ? colors.text : colors.textDim;
    final badge = switch (tab) {
      .release => const _ReleaseBadge(),
      .history => const _HistoryCount(),
      _ => null,
    };
    final shape = RoundedRectangleBorder(
      borderRadius: .circular(ft.radius.input),
      side: selected ? BorderSide(color: colors.cardBorder) : .none,
    );

    final icon = Icon(tab.icon, size: 18, color: foreground);

    return Tooltip(
      message: compact ? tab.label : '',
      child: Semantics(
        selected: selected,
        button: true,
        label: tab.label,
        child: Material(
          color: selected ? colors.cardBg : Colors.transparent,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: () => context.read<NavigatorCubit>().navigate(tab),
            child: SizedBox(
              height: 40,
              width: compact ? 40 : null,
              child: compact
                  ? Stack(
                      alignment: .center,
                      clipBehavior: .none,
                      children: [
                        icon,
                        if (tab == .release)
                          const Positioned(
                            right: -4,
                            top: 2,
                            child: _ReleaseBadge(dotOnly: true),
                          ),
                      ],
                    )
                  : Row(
                      spacing: 10,
                      children: [
                        icon,
                        AppText(
                          tab.label,
                          color: foreground,
                          variant: .custom,
                          weight: selected ? .w600 : .w500,
                        ).expanded(),
                        ?badge,
                      ],
                    ).padSym(h: 10),
            ),
          ),
        ),
      ),
    );
  }
}

/// How many releases History holds, next to the History tab.
class const _HistoryCount() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final count = context.select((HistoryBloc bloc) => bloc.state.runs.length);
    if (count == 0) return const SizedBox.shrink();

    return AppText(
      '$count',
      color: context.flushipTheme.colors.textDim,
      size: .caption,
    );
  }
}

/// Live release progress next to the Release tab.
class const _ReleaseBadge({final bool dotOnly = false})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;

    return BlocSelector<PipelineBloc, PipelineState, int?>(
      selector: (state) =>
          state.isRunning ? (state.progress * 100).round() : null,
      builder: (context, percent) {
        if (percent == null) return const SizedBox.shrink();
        if (dotOnly) {
          return Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: colors.accent, shape: .circle),
          );
        }
        return AppStatusPill(label: '$percent%', color: colors.accent);
      },
    );
  }
}

class const _IntegrationsCard() extends StatelessWidget {
  static List<bool> _connected(DistributionConfigModel dist) => [
    dist.canSendToPlayStore,
    dist.canSendToAppStore,
    dist.canSendToDrive,
    dist.canSendBuildReport,
    dist.canSendToSlack,
    dist.canSendToWhatsApp,
  ];

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;

    return BlocSelector<ConfigBloc, ConfigState, List<bool>>(
      selector: (state) => _connected(state.distribution),
      builder: (context, connected) {
        final count = connected.where((on) => on).length;

        return Material(
          color: Colors.transparent,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: colors.cardBorder),
            borderRadius: .circular(ft.radius.btn),
          ),
          child: InkWell(
            borderRadius: .circular(ft.radius.btn),
            onTap: () => context.openSettings(.integrations),
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: 8,
              children: [
                Row(
                  children: [
                    const AppText(
                      'Integrations',
                      size: .caption,
                      weight: .w600,
                    ).expanded(),
                    AppText(
                      '$count of ${connected.length}',
                      color: colors.textDim,
                      variant: .custom,
                      size: .caption,
                    ),
                  ],
                ),
                Row(
                  spacing: 4,
                  children: [
                    for (final on in connected)
                      Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: on ? colors.success : colors.cardBorder,
                          borderRadius: .circular(2),
                        ),
                      ).expanded(),
                  ],
                ),
              ],
            ).padAll(12),
          ),
        );
      },
    );
  }
}

class const _Footer() extends StatelessWidget {
  static final _socials = [
    (
      url: 'https://github.com/senpai',
      icon: Icons.code_rounded,
      label: 'GitHub',
    ),
    (
      url: 'https://www.linkedin.com/in/senpai',
      icon: Icons.work_outline_rounded,
      label: 'LinkedIn',
    ),
    (
      url: 'https://www.youtube.com/@senpai',
      icon: Icons.play_arrow_rounded,
      label: 'YouTube',
    ),
  ];

  static Future<void> _open(String url) async {
    final opened = await launchUrl(
      Uri.parse(url),
      mode: .externalApplication,
    ).catchError((_) => false);
    if (!opened) AppToast.error('Could not open $url');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;

    return Row(
      children: [
        AppText(
          'Fluship by Senpai',
          color: colors.textDim,
          variant: .custom,
          size: .caption,
        ).expanded(),
        for (final social in _socials)
          AppButton.icon(
            leading: Icon(social.icon, size: 16, color: colors.textDim),
            onPressed: () => _open(social.url),
            semanticLabel: social.label,
            tooltip: social.label,
            size: .sm,
          ),
      ],
    ).padSym(h: 6);
  }
}
