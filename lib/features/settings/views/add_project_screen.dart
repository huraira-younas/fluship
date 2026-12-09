import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_toast.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../sections/exports.dart';

/// Picks the Flutter project for a new profile, or loads a saved config.
/// Stores, testers and signing are set up in Settings afterwards.
class const AddProjectScreen({final String? previousProject, super.key})
    extends StatefulWidget {
  static const _maxWidth = 720.0;

  static Future<void> open(BuildContext context, {String? previousProject}) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AddProjectScreen(previousProject: previousProject),
        ),
      );

  @override
  State<AddProjectScreen> createState() => _AddProjectScreenState();
}

class _AddProjectScreenState extends State<AddProjectScreen> {
  var _canPop = false;

  void _save() {
    context.read<ConfigBloc>().add(
      SaveConfig(
        onSuccess: (_) {
          AppToast.success('Project added');
          if (mounted) _pop(restorePrevious: false);
        },
        onError: (error) => AppToast.error(error.message),
      ),
    );
  }

  void _close() {
    final bloc = context.read<ConfigBloc>();
    if (bloc.state.pendingImport) bloc.add(const LoadConfig());
    _pop(restorePrevious: !bloc.state.pendingImport);
  }

  void _pop({required bool restorePrevious}) {
    final bloc = context.read<ConfigBloc>();
    if (restorePrevious && bloc.state.activeProject == null) {
      if (widget.previousProject case final previous?) {
        bloc.add(SwitchProjectProfile(projectName: previous));
      }
    }
    setState(() => _canPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final canSave = context.select(
      (ConfigBloc bloc) =>
          bloc.state.activeProject != null || bloc.state.pendingImport,
    );

    final header = Row(
      spacing: ft.spacing.md,
      children: [
        AppButton.icon(
          leading: const Icon(Icons.arrow_back),
          semanticLabel: 'Back',
          variant: .secondary,
          onPressed: _close,
          tooltip: 'Back',
          size: .sm,
        ),
        const Column(
          crossAxisAlignment: .start,
          children: [
            AppText.headline('Add project', maxLines: 1),
            AppText.caption(
              'Pick the Flutter project, or load a saved config. Connect '
              'stores and testers in Settings afterwards.',
              maxLines: 2,
            ),
          ],
        ).expanded(),
        AppButton.primary(
          onPressed: canSave ? _save : null,
          label: 'Save project',
        ),
      ],
    );

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      canPop: _canPop,
      child: Scaffold(
        body: SingleChildScrollView(
          padding: .all(ft.spacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AddProjectScreen._maxWidth,
            ),
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: ft.spacing.md,
              children: [header, const ProjectPaths(), const ConfigBackup()],
            ),
          ).align(align: .topCenter),
        ).safeArea(),
      ),
    );
  }
}
