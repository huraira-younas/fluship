import 'package:fluship/features/console/utils/console_line_classifier.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/features/console/models/console_line.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_button.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/console_bloc.dart';

@immutable
class const ConsoleOutputSnapshot({
  required final int headSignature,
  required final int tailSignature,
  required final int lineCount,
  required final List<ConsoleLine> lines,
  final String? sessionId,
}) extends Equatable {
  /// Output of [sessionId], or of the active session when it is null.
  factory of(ConsoleState state, String? sessionId) {
    final id = sessionId ?? state.activeSessionId;
    final lines =
        (id == null ? null : state.sessionById(id))?.lines ?? const [];
    int signature(ConsoleLine line) =>
        Object.hash(line.stream, line.text, line.kind);

    return ConsoleOutputSnapshot(
      headSignature: lines.isEmpty ? 0 : signature(lines.first),
      tailSignature: lines.isEmpty ? 0 : signature(lines.last),
      lineCount: lines.length,
      sessionId: id,
      lines: lines,
    );
  }

  @override
  List<Object?> get props => [
    headSignature,
    tailSignature,
    sessionId,
    lineCount,
  ];
}

/// Live, selectable output of one console session.
///
/// Follows new lines while the view sits at the bottom. With [sessionId]
/// null it shows whichever session is active.
class const ConsoleOutput({
  final List<Widget> actions = const [],
  final BorderRadiusGeometry? radius,
  final String title = 'Output',
  final String? sessionId,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocSelector<ConsoleBloc, ConsoleState, ConsoleOutputSnapshot>(
      selector: (state) => ConsoleOutputSnapshot.of(state, sessionId),
      builder: (context, snapshot) {
        return _ConsoleOutputView(
          onClear: () => context.read<ConsoleBloc>().add(
            ClearConsole(sessionId: snapshot.sessionId),
          ),
          sessionId: snapshot.sessionId,
          lines: snapshot.lines,
          actions: actions,
          radius: radius,
          title: title,
        );
      },
    );
  }
}

class const _ConsoleOutputView({
  required final List<Widget> actions,
  required final BorderRadiusGeometry? radius,
  required final List<ConsoleLine> lines,
  required final VoidCallback onClear,
  required final String? sessionId,
  required final String title,
}) extends StatefulWidget {
  @override
  State<_ConsoleOutputView> createState() => _ConsoleOutputViewState();
}

class _ConsoleOutputViewState extends State<_ConsoleOutputView> {
  static const _stickThreshold = 48.0;

  final _controller = ScrollController();
  var _scrollScheduled = false;
  var _stickToBottom = true;
  String? _sessionId;

  @override
  void initState() {
    super.initState();
    _sessionId = widget.sessionId;
    _scheduleScrollToBottom(force: true);
  }

  @override
  void didUpdateWidget(covariant _ConsoleOutputView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.sessionId != _sessionId) {
      _sessionId = widget.sessionId;
      _stickToBottom = true;
      _scheduleScrollToBottom(force: true);
      return;
    }

    if (identical(oldWidget.lines, widget.lines)) return;
    _scheduleScrollToBottom();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onUserScroll() {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    _stickToBottom = position.pixels <= _stickThreshold;
  }

  void _scheduleScrollToBottom({bool force = false}) {
    if (!force && !_stickToBottom) return;
    if (_scrollScheduled) return;
    _scrollScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollScheduled = false;
      _scrollToBottom(force);
    });
  }

  void _scrollToBottom(bool force) {
    if (!mounted || !_controller.hasClients) return;
    if (!force && !_stickToBottom) return;

    final position = _controller.position;
    if (!position.hasContentDimensions) {
      _scheduleScrollToBottom(force: force);
      return;
    }

    final target = position.minScrollExtent;
    if (position.pixels > target + 1) {
      _controller.jumpTo(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;
    final lines = widget.lines;
    final colors = ft.colors;

    return Container(
      clipBehavior: .hardEdge,
      height: .infinity,
      width: .infinity,
      decoration: BoxDecoration(
        border: .all(color: colors.consoleBorder),
        borderRadius:
            widget.radius ??
            .only(
              bottomLeft: .circular(ft.radius.btn),
              bottomRight: .circular(ft.radius.btn),
            ),
        color: colors.consoleInner,
      ),
      padding: .all(ft.spacing.md),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Row(
            spacing: ft.spacing.sm,
            children: [
              AppText(
                color: colors.text,
                variant: .custom,
                weight: .w600,
                widget.title,
              ).expanded(),
              ...widget.actions,
              AppButton.ghost(
                onPressed: lines.isEmpty ? null : widget.onClear,
                label: 'Clear',
                size: .sm,
              ),
            ],
          ),
          SizedBox(height: ft.spacing.sm),
          NotificationListener<UserScrollNotification>(
            onNotification: (_) {
              _onUserScroll();
              return false;
            },
            child: SelectionArea(
              child: ListView.builder(
                controller: _controller,
                addAutomaticKeepAlives: false,
                physics: const ClampingScrollPhysics(),
                reverse: true,
                itemCount: lines.length,
                itemBuilder: (context, index) {
                  final dataIndex = lines.length - 1 - index;
                  final line = lines[dataIndex];
                  final isTail = index == 0;
                  return ConsoleLineText(
                    key: isTail
                        ? const ValueKey('console-tail')
                        : ValueKey(dataIndex),
                    line: line,
                  );
                },
              ),
            ),
          ).expanded(),
        ],
      ),
    );
  }
}

/// One console line, colored by its kind.
class const ConsoleLineText({required final ConsoleLine line, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.flushipTheme.colors;

    return AppText.custom(
      color: switch (line.displayKind) {
        .success => colors.success,
        .progress => colors.accent,
        .error => colors.danger,
        .warn => colors.warn,
        .info => colors.text,
      },
      softWrap: true,
      size: .body,
      line.text,
    );
  }
}

/// Read-only lines, such as a saved log, in the console style.
class const ConsoleLinesView({
  required final List<ConsoleLine> lines,
  final double maxHeight = 320,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ft = context.flushipTheme;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      padding: .all(ft.spacing.sm),
      decoration: BoxDecoration(
        border: .all(color: ft.colors.consoleBorder),
        borderRadius: .circular(ft.radius.input),
        color: ft.colors.consoleInner,
      ),
      child: lines.isEmpty
          ? AppText(
              'No output was saved for this step.',
              color: ft.colors.textDim,
              variant: .custom,
              size: .caption,
            )
          : SelectionArea(
              child: ListView.builder(
                itemBuilder: (_, index) => ConsoleLineText(line: lines[index]),
                itemCount: lines.length,
                shrinkWrap: true,
              ),
            ),
    );
  }
}
