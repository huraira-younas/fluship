import 'package:fluship/shared/models/base_config.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'config_bloc.dart';

/// Shortcuts for widgets that edit the active project's config.
extension ConfigContext on BuildContext {
  /// The active project's config right now, for use inside callbacks.
  ConfigState get config => read<ConfigBloc>().state;

  void updateConfig(BaseConfig config) =>
      read<ConfigBloc>().add(UpdateConfig(config: config));

  void updateConfigs(List<BaseConfig> configs) =>
      read<ConfigBloc>().add(UpdateConfigs(configs: configs));
}
