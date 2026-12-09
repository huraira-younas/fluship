import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_toggle_chip.dart';
import 'package:fluship/shared/widgets/app_text_field.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:fluship/core/validator_builder.dart';
import 'package:material_ui/material_ui.dart';

/// Adds a tester, or edits one when [initial] is given, with their groups.
class const TesterSheet({
  required final List<String> knownGroups,
  final DistributionEmail? initial,
  super.key,
}) extends StatefulWidget {
  static Future<DistributionEmail?> show(
    BuildContext context, {
    required List<String> knownGroups,
    DistributionEmail? initial,
  }) {
    return showModalBottomSheet<DistributionEmail>(
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useRootNavigator: true,
      context: context,
      builder: (ctx) {
        final bottom = MediaQuery.viewInsetsOf(ctx).bottom;

        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: TesterSheet(knownGroups: knownGroups, initial: initial),
        ).padOnly(b: bottom).align(align: .bottomCenter);
      },
    );
  }

  @override
  State<TesterSheet> createState() => _TesterSheetState();
}

class _TesterSheetState extends State<TesterSheet> {
  late final TextEditingController _email = .new(text: widget.initial?.email);
  late final TextEditingController _name = .new(text: widget.initial?.name);
  late final Set<String> _groups = {...?widget.initial?.groups};
  late final List<String> _known = {...widget.knownGroups, ..._groups}.toList();
  final _newGroup = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  final _nameValidator = ValidatorBuilder.chain()
      .required('Name is required')
      .build();

  final _emailValidator = ValidatorBuilder.chain()
      .required('Email is required')
      .email()
      .build();

  @override
  void dispose() {
    _newGroup.dispose();
    _email.dispose();
    _name.dispose();
    super.dispose();
  }

  void _addGroup(String value) {
    final name = value.trim();
    if (name.isEmpty) return;
    setState(() {
      if (!_known.contains(name)) _known.add(name);
      _groups.add(name);
    });
    _newGroup.clear();
  }

  void _submit() {
    if (_formKey.currentState?.validate() != true) return;
    _addGroup(_newGroup.text);

    Navigator.of(context).pop(
      DistributionEmail(
        groups: [
          for (final g in _known)
            if (_groups.contains(g)) g,
        ],
        enabled: widget.initial?.enabled ?? true,
        email: _email.text.trim(),
        name: _name.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final editing = widget.initial != null;

    return Material(
      color: ft.colors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: .all(.circular(ft.radius.card)),
        side: BorderSide(color: ft.colors.cardBorder),
      ),
      child: Form(
        key: _formKey,
        child:
            Column(
              mainAxisSize: .min,
              crossAxisAlignment: .stretch,
              spacing: ft.spacing.md,
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: .circular(99),
                    color: ft.colors.cardBorder,
                  ),
                  height: 4,
                  width: 40,
                ).center(),
                Column(
                  crossAxisAlignment: .start,
                  spacing: 6,
                  children: [
                    AppText.title(editing ? 'Edit tester' : 'Add tester'),
                    const AppText.label(
                      'Testers get shared builds by email. Groups let a release '
                      'pick a whole team at once.',
                    ),
                  ],
                ),
                AppTextField.label(
                  autovalidateMode: .onUserInteraction,
                  validator: _nameValidator,
                  hint: 'Alice Johnson',
                  controller: _name,
                  label: 'Name',
                ),
                AppTextField.label(
                  autovalidateMode: .onUserInteraction,
                  validator: _emailValidator,
                  keyboardType: .emailAddress,
                  hint: 'alice@example.com',
                  controller: _email,
                  label: 'Email',
                ),
                if (_known.isNotEmpty)
                  Wrap(
                    runSpacing: 6,
                    spacing: 6,
                    children: [
                      for (final group in _known)
                        AppToggleChip(
                          onChanged: (on) => setState(
                            () =>
                                on ? _groups.add(group) : _groups.remove(group),
                          ),
                          selected: _groups.contains(group),
                          label: group,
                        ),
                    ],
                  ),
                AppTextField.label(
                  label: 'Groups',
                  suffixIcon: IconButton(
                    onPressed: () => _addGroup(_newGroup.text),
                    icon: const Icon(Icons.add_rounded),
                    tooltip: 'Add group',
                  ),
                  hint: 'New group, such as QA or Client',
                  textInputAction: .done,
                  onSubmitted: _addGroup,
                  controller: _newGroup,
                ),
                Row(
                  spacing: ft.spacing.sm,
                  children: [
                    AppButton.ghost(
                      onPressed: () => Navigator.of(context).pop(),
                      label: 'Cancel',
                    ).expanded(),
                    AppButton.primary(
                      label: editing ? 'Save' : 'Add tester',
                      onPressed: _submit,
                    ).expanded(),
                  ],
                ),
              ],
            ).padOnly(
              l: ft.spacing.lg,
              t: ft.spacing.md,
              r: ft.spacing.lg,
              b: ft.spacing.lg,
            ),
      ),
    ).padAll(ft.spacing.sm);
  }
}
