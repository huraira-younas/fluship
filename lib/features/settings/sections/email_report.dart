import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/features/config/bloc/config_context.dart';
import 'package:fluship/features/config/bloc/config_bloc.dart';
import 'package:fluship/shared/widgets/app_text_field.dart';
import 'package:fluship/shared/widgets/app_card.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The Gmail account that sends the build report, and who receives it.
class const EmailReport({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocSelector<ConfigBloc, ConfigState, ReportRecipientConfig>(
      selector: (s) =>
          s.distribution.reportRecipient ?? const ReportRecipientConfig(),
      builder: (context, report) {
        void update(ReportRecipientConfig next) => context.updateConfig(
          context.config.distribution.copyWith(reportRecipient: next),
        );

        return AppCard(
          title: 'Email report',
          description:
              'Fluship sends the report from your Gmail account. Create an App '
              'Password under Google Account → Security → 2-Step Verification.',
          spacing: 15,
          children: [
            AppTextField.label(
              onChanged: (value) =>
                  update(report.copyWith(gmailAddress: value)),
              initialValue: report.gmailAddress,
              keyboardType: .emailAddress,
              label: 'Gmail address',
              hint: 'you@gmail.com',
            ),
            AppTextField.label(
              onChanged: (value) => update(report.copyWith(appPassword: value)),
              initialValue: report.appPassword,
              hint: '••••••••••••••••',
              label: 'App password',
              obscureText: true,
            ),
            AppTextField.label(
              onChanged: (value) =>
                  update(report.copyWith(reportRecipient: value)),
              initialValue: report.reportRecipient,
              keyboardType: .emailAddress,
              hint: 'reports@example.com',
              label: 'Report recipient',
            ),
          ],
        );
      },
    );
  }
}
