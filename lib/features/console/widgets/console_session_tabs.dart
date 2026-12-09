import 'package:fluship/features/console/models/console_session.dart';
import 'package:fluship/core/app_theme/fluship_theme_extension.dart';
import 'package:fluship/core/app_theme/terminal_colors.dart';
import 'package:fluship/shared/extensions/widget_extensions.dart';
import 'package:fluship/shared/widgets/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'console_close_session.dart';
import '../bloc/console_bloc.dart';

const _animDuration = Duration(milliseconds: 200);

List<ConsoleSession> pipelineFirstSessions(List<ConsoleSession> sessions) {
  final pipeline = <ConsoleSession>[];
  final others = <ConsoleSession>[];
  for (final session in sessions) {
    if (isPipelineConsoleSession(session.id)) {
      pipeline.add(session);
    } else {
      others.add(session);
    }
  }
  return [...pipeline, ...others];
}

bool canCloseConsoleTab(int userSessionCount, ConsoleSession session) {
  if (isPipelineConsoleSession(session.id)) return true;
  return userSessionCount > 1;
}

class const ConsoleSessionTabsData({
  required final int userSessionCount,
  required final String? activeSessionId,
  required final bool canAddSession,
  required final List<ConsoleSession> sessions,
});

class const ConsoleSessionTabs({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocSelector<ConsoleBloc, ConsoleState, ConsoleSessionTabsData>(
      selector: (state) {
        final sessions = pipelineFirstSessions(state.sessions);
        final userSessionCount = state.sessions
            .where((session) => !isPipelineConsoleSession(session.id))
            .length;

        return ConsoleSessionTabsData(
          activeSessionId: state.activeSessionId,
          canAddSession: state.canAddSession,
          userSessionCount: userSessionCount,
          sessions: sessions,
        );
      },
      builder: (context, data) {
        final bloc = context.read<ConsoleBloc>();

        return _ConsoleSessionTabsBar(
          onAddSession: data.canAddSession
              ? () => bloc.add(const CreateSession())
              : null,
          onSelectSession: (sessionId) =>
              bloc.add(SelectSession(sessionId: sessionId)),
          onCloseSession: (session) => _closeSession(session, context, bloc),
          userSessionCount: data.userSessionCount,
          activeSessionId: data.activeSessionId,
          sessions: data.sessions,
        );
      },
    );
  }
}

Future<void> _closeSession(
  ConsoleSession session,
  BuildContext context,
  ConsoleBloc bloc,
) async {
  final confirmed = await confirmCloseSession(context, session);
  if (!confirmed || !context.mounted) return;

  if (isPipelineConsoleSession(session.id)) {
    bloc.add(ClosePipelineSession(sessionId: session.id));
  } else {
    bloc.add(CloseSession(sessionId: session.id));
  }
}

class _TabEntry({
  required var ConsoleSession session,
  required final AnimationController controller,
}) {
  this : key = GlobalKey();

  final GlobalKey key;
}

class const _ConsoleSessionTabsBar({
  required final int userSessionCount,
  required final void Function(String sessionId) onSelectSession,
  required final String? activeSessionId,
  required final Future<void> Function(ConsoleSession session) onCloseSession,
  required final VoidCallback? onAddSession,
  required final List<ConsoleSession> sessions,
}) extends StatefulWidget {
  @override
  State<_ConsoleSessionTabsBar> createState() => _ConsoleSessionTabsBarState();
}

class _ConsoleSessionTabsBarState extends State<_ConsoleSessionTabsBar>
    with TickerProviderStateMixin {
  late final ScrollController _scrollController;
  final List<_TabEntry> _entries = [];

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();

    for (final session in widget.sessions) {
      _entries.add(
        _TabEntry(
          session: session,
          controller: AnimationController(
            duration: _animDuration,
            vsync: this,
            value: 1.0,
          ),
        ),
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToActive(animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant _ConsoleSessionTabsBar oldWidget) {
    super.didUpdateWidget(oldWidget);

    final nextIds = widget.sessions.map((s) => s.id).toSet();
    for (final entry in List.of(_entries)) {
      if (!nextIds.contains(entry.session.id)) {
        _animateRemove(entry);
      }
    }

    final currentIds = _entries.map((e) => e.session.id).toSet();
    for (final session in widget.sessions) {
      final existing = _entries
          .where((e) => e.session.id == session.id)
          .firstOrNull;
      if (existing != null) {
        existing.session = session;
      } else if (!currentIds.contains(session.id)) {
        final controller = AnimationController(
          duration: _animDuration,
          vsync: this,
        );
        _entries.add(_TabEntry(session: session, controller: controller));
        controller.forward();
      }
    }

    _reorderEntriesToMatchSessions();

    if (oldWidget.activeSessionId != widget.activeSessionId) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActive());
    }
  }

  void _reorderEntriesToMatchSessions() {
    final order = widget.sessions.map((session) => session.id).toList();
    _entries.sort((a, b) {
      final ai = order.indexOf(a.session.id);
      final bi = order.indexOf(b.session.id);
      return ai.compareTo(bi);
    });
  }

  void _animateRemove(_TabEntry entry) {
    entry.controller.reverse().then((_) {
      if (!mounted) return;
      setState(() {
        _entries.removeWhere((e) => e.session.id == entry.session.id);
      });
      entry.controller.dispose();
    });
  }

  void _scrollToActive({bool animate = true}) {
    final active = _entries
        .where((e) => e.session.id == widget.activeSessionId)
        .firstOrNull;
    if (active == null) return;

    final tabContext = active.key.currentContext;
    if (tabContext == null) return;

    final scrollable = Scrollable.maybeOf(tabContext);
    if (scrollable == null) return;

    final renderObject = tabContext.findRenderObject();
    if (renderObject == null) return;

    scrollable.position.ensureVisible(
      duration: animate ? _animDuration : .zero,
      curve: Curves.easeInOut,
      alignment: 0.5,
      renderObject,
    );
  }

  @override
  void dispose() {
    for (final entry in _entries) {
      entry.controller.dispose();
    }
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const .fromLTRB(8, 8, 8, 0),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: TerminalColors.border)),
        color: TerminalColors.strip,
      ),
      child: SingleChildScrollView(
        controller: _scrollController,
        scrollDirection: .horizontal,
        child: Row(
          crossAxisAlignment: .end,
          spacing: 2,
          children: [
            ..._entries.map((entry) {
              final session = entry.session;
              final showClose = canCloseConsoleTab(
                widget.userSessionCount,
                session,
              );

              return _TabEnterExitTransition(
                animation: entry.controller,
                child: _SessionTab(
                  onClose: showClose
                      ? () => widget.onCloseSession(session)
                      : null,
                  onTap: () => widget.onSelectSession(session.id),
                  isSelected: session.id == widget.activeSessionId,
                  isRunning: session.isRunning,
                  title: session.title,
                  key: entry.key,
                ),
              );
            }),
            _AddTabButton(onTap: widget.onAddSession),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Enter / exit transition — slide-expand + fade (Chrome-like)
// ---------------------------------------------------------------------------

class const _TabEnterExitTransition({
  required final Animation<double> animation,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeInOut);
    return FadeTransition(
      opacity: curved,
      child: SizeTransition(
        alignment: const Alignment(-1.0, 0.0),
        sizeFactor: curved,
        axis: .horizontal,
        child: child,
      ),
    );
  }
}

/// One tab: a live dot while it runs, its name, and a close button.
class const _SessionTab({
  required final bool isSelected,
  required final bool isRunning,
  required final VoidCallback? onClose,
  required final VoidCallback onTap,
  required final String title,
  super.key,
}) extends StatelessWidget {
  static const _radius = BorderRadius.vertical(top: .circular(7));

  @override
  Widget build(BuildContext context) {
    final accent = context.flushipTheme.colors.accent;
    final onClose = this.onClose;

    return Semantics(
      selected: isSelected,
      button: true,
      child: Material(
        color: isSelected ? TerminalColors.tab : Colors.transparent,
        borderRadius: _radius,
        child: InkWell(
          borderRadius: _radius,
          onTap: onTap,
          child: SizedBox(
            height: 34,
            child: Row(
              mainAxisSize: .min,
              spacing: 7,
              children: [
                if (isRunning)
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: accent, shape: .circle),
                  ),
                AppText(
                  title,
                  color: isSelected
                      ? TerminalColors.bright
                      : TerminalColors.dim,
                  weight: isSelected ? .w500 : .w400,
                  size: .caption,
                ),
                if (onClose != null)
                  _IconTap(
                    tooltip: 'Close $title',
                    icon: Icons.close_rounded,
                    onTap: onClose,
                    size: 22,
                  )
                else
                  const SizedBox(width: 4),
              ],
            ).padOnly(l: 12, r: 4),
          ),
        ),
      ),
    );
  }
}

class const _AddTabButton({required final VoidCallback? onTap})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return _IconTap(
      tooltip: onTap == null ? 'Up to 3 shells' : 'New shell',
      icon: Icons.add_rounded,
      onTap: onTap,
      size: 30,
    ).padOnly(l: 4, b: 2);
  }
}

class const _IconTap({
  required final VoidCallback? onTap,
  required final String tooltip,
  required final IconData icon,
  required final double size,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: .circular(6),
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: Icon(
            color: onTap == null
                ? TerminalColors.dim.withValues(alpha: 0.4)
                : TerminalColors.dim,
            size: size > 24 ? 16 : 13,
            icon,
          ),
        ),
      ),
    );
  }
}
