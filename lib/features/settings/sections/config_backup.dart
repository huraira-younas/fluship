import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/services/file_picker_service.dart';

import 'dart:convert' show JsonEncoder, jsonDecode, utf8;

import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_toast.dart';
import 'package:fluship/shared/widgets/app_card.dart';
import 'package:fluship/di/locator.dart';
import 'package:fluship/shared/widgets/app_confirm_dialog.dart';
import 'package:material_ui/material_ui.dart';

import 'dart:io' show File;

/// Export, and import when [allowImport] is set. Import only belongs on a
/// screen with a Save Profile button: the import stays unsaved until then.
class const ConfigBackup({super.key, final bool allowImport = true})
    extends StatelessWidget {
  Future<void> _export() async {
    final bloc = getIt<ConfigBloc>();
    final json = bloc.exportConfig();

    final projectName = bloc.state.activeProject ?? 'fluship';
    const encoder = JsonEncoder.withIndent('  ');
    final content = encoder.convert(json);

    final path = await getIt<FilePickerService>().saveFile(
      fileName: '${projectName}_config.json',
      dialogTitle: 'Export Fluship Config',
      bytes: utf8.encode(content),
    );

    if (path == null) return;

    final filePath = path.endsWith('.json') ? path : '$path.json';
    await File(filePath).writeAsString(content);
    AppToast.success('Config exported successfully.');
  }

  Future<void> _import(BuildContext context) async {
    final path = await getIt<FilePickerService>().pickFile(
      dialogTitle: 'Import Fluship Config',
      allowedExtensions: ['json'],
    );

    if (path == null) return;
    if (!context.mounted) return;

    final confirmed = await _confirmImport(context);
    if (!confirmed) return;

    try {
      final content = await File(path).readAsString();
      final data = jsonDecode(content) as Map<String, dynamic>;

      getIt<ConfigBloc>().add(
        ImportConfig(
          data: data,
          onError: (e) => AppToast.error(e.message),
          onSuccess: (_) => AppToast.info(
            'Save the profile to keep these settings.',
            title: 'Config loaded',
          ),
        ),
      );
    } catch (e) {
      AppToast.error('Invalid config file: $e');
    }
  }

  Future<bool> _confirmImport(BuildContext context) => AppConfirmDialog.show(
    message: 'The form will show the imported settings. Nothing is stored until you click Save Profile.',
    title: 'Load this config?',
    confirmLabel: 'Import',
    destructive: false,
    context,
  );

  @override
  Widget build(BuildContext context) {
    return AppCard(
      title: 'Config Backup',
      description: allowImport
          ? 'Export your pipeline config as JSON or import a previously saved one.'
          : 'Export your pipeline config as JSON. Import one from Add project.',
      spacing: 15,
      children: [
        Row(
          spacing: 10,
          children: [
            AppButton.outline(label: 'Export', onPressed: _export),
            if (allowImport)
              AppButton.outline(
                onPressed: () => _import(context),
                label: 'Import',
              ),
          ],
        ),
      ],
    );
  }
}
