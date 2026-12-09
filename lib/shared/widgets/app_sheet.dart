import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:material_ui/material_ui.dart';

import 'dart:ui' show ImageFilter;

/// A bottom sheet card with a title over a blurred page. Every sheet in the
/// app opens through [show], so they share the frame, width and blur.
abstract final class AppSheet {
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    required String title,
    double maxWidth = 480,
    String? subtitle,
  }) {
    final navigator = Navigator.of(context, rootNavigator: true);

    return navigator.push(
      _BlurredSheetRoute<T>(
        capturedThemes: InheritedTheme.capture(
          to: navigator.context,
          from: context,
        ),
        barrierLabel: MaterialLocalizations.of(context).scrimLabel,
        modalBarrierColor: Colors.black.withValues(alpha: 0.3),
        constraints: BoxConstraints(maxWidth: maxWidth),
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
        elevation: 0,
        builder: (sheet) =>
            _Frame(subtitle: subtitle, title: title, child: builder(sheet)),
      ),
    );
  }
}

class _BlurredSheetRoute<T>({
  required super.isScrollControlled,
  required super.capturedThemes,
  required super.backgroundColor,
  required super.barrierLabel,
  required super.constraints,
  required super.elevation,
  required super.builder,
  super.modalBarrierColor,
}) extends ModalBottomSheetRoute<T> {
  static final _blur = ImageFilter.blur(sigmaX: 6, sigmaY: 6);

  @override
  ImageFilter? get filter => _blur;
}

class const _Frame({
  required final String? subtitle,
  required final String title,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final colors = ft.colors;

    return Material(
      color: colors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: .circular(ft.radius.card),
        side: BorderSide(color: colors.cardBorder),
      ),
      child:
          Column(
            crossAxisAlignment: .stretch,
            mainAxisSize: .min,
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: .circular(99),
                  color: colors.cardBorder,
                ),
                height: 4,
                width: 40,
              ).center(),
              SizedBox(height: ft.spacing.lg),
              AppText.title(title),
              if (subtitle case final subtitle?) ...[
                const SizedBox(height: 6),
                AppText.label(subtitle),
              ],
              SizedBox(height: ft.spacing.md),
              child.flexible(),
            ],
          ).padOnly(
            l: ft.spacing.lg,
            t: ft.spacing.md,
            r: ft.spacing.lg,
            b: ft.spacing.lg,
          ),
    ).padOnly(
      b: MediaQuery.viewInsetsOf(context).bottom + ft.spacing.sm,
      l: ft.spacing.sm,
      r: ft.spacing.sm,
    );
  }
}
