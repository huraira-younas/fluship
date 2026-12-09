import 'package:fluship/services/signing/android_signing_service.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_status_pill.dart';
import 'package:fluship/services/file_picker_service.dart';
import 'package:fluship/shared/widgets/app_text_field.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:fluship/shared/widgets/app_section.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_toast.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:fluship/services/file_revealer.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fluship/di/locator.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/field_button.dart';

/// Shows how the project signs Android release builds and helps set it up.
class const SigningSection({super.key}) extends StatefulWidget {
  @override
  State<SigningSection> createState() => _SigningSectionState();
}

class _SigningSectionState extends State<SigningSection> {
  final _service = getIt<AndroidSigningService>();

  Future<AndroidSigning>? _signing;
  ({String sha1, String sha256})? _prints;
  String _project = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load(context.read<ConfigBloc>().state.appInfo.flutterProjectPath);
  }

  void _load(String? project) => setState(() {
    _project = project ?? '';
    _prints = null;
    _signing = _project.isEmpty ? null : _service.inspect(_project);
  });

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      AppToast.success(done);
      _load(_project);
    } catch (error) {
      AppToast.error('$error'.replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _keystore({required bool create}) async {
    final input = await _KeystoreDialog.show(context, create: create);
    if (input == null) return;

    await _run(
      () => create
          ? _service.create(
              organization: input.organization,
              commonName: input.name,
              password: input.password,
              alias: input.alias,
              _project,
            )
          : _service.link(
              keyPassword: input.keyPassword,
              storePassword: input.password,
              keystorePath: input.path,
              alias: input.alias,
              _project,
            ),
      create ? 'Upload keystore created' : 'Keystore linked',
    );
  }

  Future<void> _fingerprints() async {
    setState(() => _busy = true);
    try {
      final prints = await _service.fingerprints(_project);
      if (mounted) setState(() => _prints = prints);
    } catch (error) {
      AppToast.error('$error'.replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy(String text, String what) async {
    await Clipboard.setData(ClipboardData(text: text));
    AppToast.success('$what copied');
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ConfigBloc, ConfigState>(
      listenWhen: (a, b) =>
          a.appInfo.flutterProjectPath != b.appInfo.flutterProjectPath,
      listener: (_, state) => _load(state.appInfo.flutterProjectPath),
      child: FutureBuilder<AndroidSigning>(
        future: _signing,
        builder: (context, snapshot) {
          final signing = snapshot.data;
          return AppSection(
            title: 'Android signing',
            subtitle:
                'Google Play needs every update signed with the same upload '
                'key. Back up the keystore and its password.',
            trailing: AppButton.icon(
              onPressed: _busy ? null : () => _load(_project),
              leading: const Icon(Icons.refresh_rounded, size: 18),
              variant: .secondary,
              tooltip: 'Check again',
              size: .sm,
            ),
            children: [
              if (signing == null)
                const LinearProgressIndicator()
              else
                ..._body(context, signing),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _body(BuildContext context, AndroidSigning signing) {
    final ft = context.flushipTheme;
    final kotlin = signing.gradlePath.endsWith('.kts');

    return [
      _Check(
        ok: signing.hasProperties,
        label: 'android/key.properties',
        detail: signing.hasProperties
            ? 'Found'
            : 'Missing. Create or link a keystore.',
      ),
      if (signing.hasProperties) ...[
        _Check(
          ok: signing.keystoreExists,
          label: 'Keystore file',
          detail: signing.keystorePath ?? 'storeFile is not set',
          action: signing.keystoreExists
              ? (
                  onPressed: () => FileRevealer.reveal(signing.keystorePath!),
                  label: 'Show',
                )
              : null,
        ),
        _Check(
          ok: signing.keyAlias != null && signing.hasPasswords,
          label: 'Alias and passwords',
          detail: signing.keyAlias == null
              ? 'keyAlias is not set'
              : signing.hasPasswords
              ? 'Alias "${signing.keyAlias}"'
              : 'storePassword or keyPassword is empty',
        ),
      ],
      _Check(
        ok: signing.gradleUsesIt,
        label: 'Gradle signs release builds',
        detail: signing.gradleUsesIt
            ? 'android/app/${kotlin ? 'build.gradle.kts' : 'build.gradle'} reads key.properties'
            : 'Release builds use the debug key until Gradle reads key.properties.',
        action: signing.gradleUsesIt
            ? null
            : (
                onPressed: () => _copy(
                  AndroidSigningService.gradleSnippet(kotlin: kotlin),
                  'Gradle setup',
                ),
                label: 'Copy setup',
              ),
      ),
      _Check(
        ok: signing.ignoredByGit,
        label: 'Kept out of git',
        detail: signing.ignoredByGit
            ? 'android/.gitignore lists key.properties'
            : 'Passwords could be committed.',
        action: signing.ignoredByGit
            ? null
            : (
                onPressed: () => _run(
                  () => _service.ignoreInGit(_project),
                  'Added to android/.gitignore',
                ),
                label: 'Fix',
              ),
      ),
      if (_prints case (:final sha1, :final sha256))
        for (final (label, value) in [('SHA-1', sha1), ('SHA-256', sha256)])
          Row(
            spacing: ft.spacing.sm,
            children: [
              SizedBox(width: 64, child: AppText(label, weight: .w600)),
              SelectableText(
                value,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ).expanded(),
              AppButton.icon(
                onPressed: () => _copy(value, label),
                leading: const Icon(Icons.copy_rounded, size: 16),
                tooltip: 'Copy $label',
                variant: .ghost,
                size: .sm,
              ),
            ],
          ),
      Wrap(
        spacing: ft.spacing.sm,
        runSpacing: ft.spacing.sm,
        children: [
          if (!signing.keystoreExists)
            AppButton.primary(
              onPressed: _busy ? null : () => _keystore(create: true),
              leading: const Icon(Icons.key_rounded, size: 18),
              label: 'Create upload keystore',
            ),
          AppButton.secondary(
            onPressed: _busy ? null : () => _keystore(create: false),
            label: signing.keystoreExists
                ? 'Use another keystore'
                : 'Use existing keystore',
          ),
          if (signing.isReady && _prints == null)
            AppButton.secondary(
              onPressed: _busy ? null : _fingerprints,
              label: 'Show fingerprints',
            ),
        ],
      ),
    ];
  }
}

class const _Check({
  required final String detail,
  required final String label,
  required final bool ok,
  final ({String label, VoidCallback onPressed})? action,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;

    return Row(
      spacing: 10,
      children: [
        Icon(
          ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
          color: ok ? colors.success : colors.warn,
          size: 18,
        ),
        Column(
          crossAxisAlignment: .start,
          spacing: 2,
          children: [
            AppText(label, weight: .w600),
            AppText(
              detail,
              color: colors.textDim,
              variant: .custom,
              size: .caption,
            ),
          ],
        ).expanded(),
        if (action case (:final label, :final onPressed))
          AppButton.secondary(onPressed: onPressed, label: label, size: .sm)
        else if (!ok)
          AppStatusPill(label: 'Needs work', color: colors.warn),
      ],
    );
  }
}

typedef _KeystoreInput = ({
  String organization,
  String keyPassword,
  String password,
  String alias,
  String name,
  String path,
});

class const _KeystoreDialog({required final bool create})
    extends StatefulWidget {
  static Future<_KeystoreInput?> show(
    BuildContext context, {
    required bool create,
  }) => showDialog<_KeystoreInput>(
    builder: (_) => _KeystoreDialog(create: create),
    context: context,
  );

  @override
  State<_KeystoreDialog> createState() => _KeystoreDialogState();
}

class _KeystoreDialogState extends State<_KeystoreDialog> {
  var _organization = '';
  var _keyPassword = '';
  var _password = '';
  var _confirm = '';
  var _alias = 'upload';
  var _name = '';
  var _path = '';

  String? get _problem => switch (widget.create) {
    true when _name.trim().isEmpty => 'Enter your name or company.',
    true when _password.length < 6 => 'Use a password of 6 or more characters.',
    true when _password != _confirm => 'The passwords do not match.',
    false when _path.isEmpty => 'Pick the keystore file.',
    false when _password.isEmpty => 'Enter the keystore password.',
    _ when _alias.trim().isEmpty => 'Enter the key alias.',
    _ => null,
  };

  Future<void> _pick() async {
    final path = await getIt<FilePickerService>().pickFile(
      allowedExtensions: ['jks', 'keystore', 'p12'],
      dialogTitle: 'Select your upload keystore',
    );
    if (path != null) setState(() => _path = path);
  }

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final create = widget.create;
    final problem = _problem;

    Widget field(
      String label,
      String hint,
      ValueChanged<String> onChanged, {
      String? initial,
      bool secret = false,
    }) => AppTextField.label(
      onChanged: (value) => setState(() => onChanged(value)),
      initialValue: initial,
      obscureText: secret,
      label: label,
      hint: hint,
    );

    return AlertDialog(
      backgroundColor: ft.colors.cardBg,
      title: AppText.title(
        create ? 'Create upload keystore' : 'Use existing keystore',
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: .stretch,
            mainAxisSize: .min,
            spacing: ft.spacing.md,
            children: [
              if (create)
                AppText(
                  'Fluship saves it as android/app/'
                  '${AndroidSigningService.keystoreName} and writes '
                  'android/key.properties.',
                  color: ft.colors.textDim,
                  variant: .custom,
                  size: .caption,
                )
              else
                FieldButton(
                  hint: 'upload-keystore.jks',
                  label: 'Keystore file',
                  onBrowse: _pick,
                  value: _path,
                ),
              field('Key alias', 'upload', (v) => _alias = v, initial: _alias),
              field(
                create ? 'Password' : 'Keystore password',
                '••••••••',
                (v) => _password = v,
                secret: true,
              ),
              if (create) ...[
                field(
                  'Confirm password',
                  '••••••••',
                  (v) => _confirm = v,
                  secret: true,
                ),
                field('Your name or company', 'Jane Doe', (v) => _name = v),
                field('Organization (optional)', 'Acme Inc', (v) {
                  _organization = v;
                }),
              ] else
                field(
                  'Key password (if different)',
                  'Same as the keystore password',
                  (v) => _keyPassword = v,
                  secret: true,
                ),
              if (problem != null)
                AppText(
                  problem,
                  color: ft.colors.textDim,
                  variant: .custom,
                  size: .caption,
                ),
            ],
          ),
        ),
      ),
      actions: [
        AppButton.ghost(
          onPressed: () => Navigator.of(context).pop(),
          label: 'Cancel',
        ),
        AppButton.primary(
          onPressed: problem != null
              ? null
              : () => Navigator.of(context).pop((
                  keyPassword: _keyPassword.isEmpty ? _password : _keyPassword,
                  organization: _organization,
                  alias: _alias.trim(),
                  password: _password,
                  name: _name,
                  path: _path,
                )),
          label: create ? 'Create' : 'Use keystore',
        ),
      ],
    );
  }
}
