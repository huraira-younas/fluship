import 'package:fluship/features/pipeline/bloc/pipeline_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'release_setup_view.dart';
import 'release_live_view.dart';

/// Plans the next release, then follows it while it runs.
class const ReleaseScreen({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocSelector<PipelineBloc, PipelineState, bool>(
      selector: (state) => state.isPanelVisible,
      builder: (context, live) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: live
            ? const ReleaseLiveView(key: ValueKey('live'))
            : const ReleaseSetupView(key: ValueKey('setup')),
      ),
    );
  }
}
