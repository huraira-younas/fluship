import 'package:fluship/features/pipeline/bloc/pipeline_bloc.dart';
import 'package:fluship/shared/widgets/app_confirm_dialog.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Asks first, then cancels the release that is running.
Future<void> cancelRelease(BuildContext context) async {
  final bloc = context.read<PipelineBloc>();
  final confirmed = await AppConfirmDialog.show(
    message:
        'The step that is running stops now and the rest are skipped. '
        'Files already uploaded stay where they are.',
    title: 'Cancel this release?',
    confirmLabel: 'Cancel release',
    cancelLabel: 'Keep going',
    context,
  );
  if (confirmed) bloc.add(const CancelPipeline());
}
