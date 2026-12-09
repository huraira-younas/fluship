import 'package:material_ui/material_ui.dart'
    show BuildContext, IconData, Icons;
import 'package:flutter_bloc/flutter_bloc.dart';

enum LayoutTabs(final String label, final IconData icon) {
  release('Release', Icons.send_rounded),
  history('History', Icons.history_rounded),
  terminal('Terminal', Icons.terminal_rounded),
  processes('Processes', Icons.memory_rounded),
  settings('Settings', Icons.tune_rounded),
}

enum SettingsTab { project, integrations, testers, signing, appearance }

class NavigatorCubit() extends Cubit<LayoutTabs> {
  this : super(.release);

  void navigate(LayoutTabs value) => emit(value);
}

/// The tab Settings shows, so other pages can open it at the right place.
class SettingsTabCubit() extends Cubit<SettingsTab> {
  this : super(.project);

  void select(SettingsTab tab) => emit(tab);
}

extension SettingsNavigation on BuildContext {
  /// Shows Settings at [tab].
  void openSettings([SettingsTab tab = .project]) {
    read<SettingsTabCubit>().select(tab);
    read<NavigatorCubit>().navigate(.settings);
  }
}
