import 'package:fluship/features/console/utils/console_line_classifier.dart';
import 'package:fluship/core/app_theme/terminal_colors.dart';
import 'package:fluship/features/console/models/console_line.dart';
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

/// Live, selectable output of one console session, on a dark surface.
///
/// Follows new lines while the view sits at the bottom. With [sessionId]
/// null it shows whichever session is active.
class const ConsoleOutput({
  final EdgeInsetsGeometry padding = const .symmetric(
    horizontal: 16,
    vertical: 12,
  ),
  final String? sessionId,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocSelector<ConsoleBloc, ConsoleState, ConsoleOutputSnapshot>(
      selector: (state) => ConsoleOutputSnapshot.of(state, sessionId),
      builder: (context, snapshot) {
        return _ConsoleOutputView(
          sessionId: snapshot.sessionId,
          lines: snapshot.lines,
          padding: padding,
        );
      },
    );
  }
}

class const _ConsoleOutputView({
  required final EdgeInsetsGeometry padding,
  required final List<ConsoleLine> lines,
  required final String? sessionId,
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
    _stickToBottom = _controller.position.pixels <= _stickThreshold;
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
    final lines = widget.lines;

    return NotificationListener<UserScrollNotification>(
      onNotification: (_) {
        _onUserScroll();
        return false;
      },
      child: SelectionArea(
        child: ListView.builder(
          physics: const ClampingScrollPhysics(),
          addAutomaticKeepAlives: false,
          controller: _controller,
          padding: widget.padding,
          itemCount: lines.length,
          reverse: true,
          itemBuilder: (context, index) {
            final dataIndex = lines.length - 1 - index;
            return ConsoleLineText(
              key: index == 0
                  ? const ValueKey('console-tail')
                  : ValueKey(dataIndex),
              line: lines[dataIndex],
            );
          },
        ),
      ),
    );
  }
}

/// One console line, colored by its kind.
class const ConsoleLineText({required final ConsoleLine line, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Text(
      line.text.isEmpty ? ' ' : line.text,
      style: TerminalColors.mono.copyWith(
        color: switch (line.displayKind) {
          .success => TerminalColors.ok,
          .progress => TerminalColors.cmd,
          .error => TerminalColors.err,
          .warn => TerminalColors.warn,
          .info => TerminalColors.info,
        },
      ),
      softWrap: true,
    );
  }
}

/// Read-only lines, such as a saved log, in the terminal style.
class const ConsoleLinesView({
  required final List<ConsoleLine> lines,
  final double maxHeight = 320,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      padding: const .symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: .circular(8),
        color: TerminalColors.bg,
      ),
      child: lines.isEmpty
          ? const AppText(
              'No output was saved for this step.',
              color: TerminalColors.dim,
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
