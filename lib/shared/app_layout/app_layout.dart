import 'package:fluship/features/process_manager/views/process_manager_screen.dart';
import 'package:fluship/features/history/views/history_screen.dart';
import 'package:fluship/features/history/widgets/history_loader.dart';
import 'package:fluship/features/release/views/release_screen.dart';
import 'package:fluship/core/responsive/models/layout_constraints.dart';
import 'package:fluship/features/settings/views/settings_screen.dart';
import 'package:fluship/features/console/views/console_screen.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'navigator_cubit.dart';
import 'app_sidebar.dart';

/// App shell: pinned navigation and the page for the selected tab.
///
/// Each page owns its scrolling, so the sidebar never moves with it.
class const LayoutScreen({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tab = context.watch<NavigatorCubit>().state;

    return Scaffold(
      body: HistoryLoader(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            if (width < LayoutConstraints.material3.minWidth) {
              return const AppText.danger(
                'Make the window wider to use Fluship.',
              ).center();
            }

            final mode = ShellMode.forWidth(width);
            // Pages fill the body, so a short one starts at the top instead of
            // being centered by the switcher's default stack.
            final page = AnimatedSwitcher(
              layoutBuilder: (current, previous) =>
                  Stack(fit: .expand, children: [...previous, ?current]),
              duration: const Duration(milliseconds: 200),
              child: KeyedSubtree(
                key: ValueKey(tab),
                child: _Page(tab: tab),
              ),
            );

            return Flex(
              direction: mode == .topBar ? .vertical : .horizontal,
              crossAxisAlignment: .stretch,
              children: [
                AppSidebar(mode: mode),
                page.expanded(),
              ],
            );
          },
        ),
      ),
    );
  }
}

class const _Page({required final LayoutTabs tab}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return switch (tab) {
      .release => const ReleaseScreen(),
      .history => const HistoryScreen(),
      .terminal => const ConsoleScreen(),
      .processes => const ProcessManagerScreen(),
      .settings => const SettingsScreen(),
    };
  }
}
