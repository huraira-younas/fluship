import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/history_bloc.dart';

/// Keeps History loaded for the open project, so every tab can read it.
class const HistoryLoader({required final Widget child, super.key})
    extends StatefulWidget {
  @override
  State<HistoryLoader> createState() => _HistoryLoaderState();
}

class _HistoryLoaderState extends State<HistoryLoader> {
  @override
  void initState() {
    super.initState();
    _load(context.read<ConfigBloc>().state.activeProject);
  }

  void _load(String? project) =>
      context.read<HistoryBloc>().add(LoadHistory(project: project));

  @override
  Widget build(BuildContext context) {
    return BlocListener<ConfigBloc, ConfigState>(
      listenWhen: (previous, current) =>
          previous.activeProject != current.activeProject,
      listener: (_, state) => _load(state.activeProject),
      child: widget.child,
    );
  }
}
