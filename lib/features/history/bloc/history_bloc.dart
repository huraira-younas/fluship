import 'dart:async' show StreamSubscription;

import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:fluship/shared/models/release/release_target.dart';
import 'package:fluship/features/console/models/console_line.dart';
import 'package:fluship/services/history/run_history_store.dart';
import 'package:fluship/shared/models/history/run_record.dart';
import 'package:fluship/services/history/reshare_service.dart';
import 'package:fluship/services/distribution/distribution.dart';
import 'package:fluship/core/base_bloc/base_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';

part 'history_event.dart';
part 'history_state.dart';

class HistoryBloc({
  required final RunHistoryStore _store,
  required final ReshareService _reshare,
}) extends BaseBloc<HistoryEvent, HistoryState> {
  this : super(HistoryState.empty()) {
    on<ClearReshare>(handler(_onClearReshare));
    on<ReshareRun>(handler(_onReshareRun));
    on<LoadHistory>(handler(_onLoadHistory));
    on<SelectRun>(handler(_onSelectRun));
    on<DeleteRun>(handler(_onDeleteRun));

    _changes = _store.changes.listen((project) {
      if (project == state.project) add(LoadHistory(project: project));
    });
  }

  late final StreamSubscription<String> _changes;

  @override
  Future<void> close() async {
    await _changes.cancel();
    return super.close();
  }

  Future<void> _onLoadHistory(
    Emitter<HistoryState> emit,
    LoadHistory event,
  ) async {
    final project = event.project;
    if (project == null) return emit(HistoryState.empty());

    final sameProject = project == state.project;
    emit(
      (sameProject ? state : HistoryState.empty()).copyWith(
        project: project,
        loading: true,
      ),
    );

    final runs = await _store.list(project);
    final selected =
        runs.where((run) => run.id == state.selectedId).firstOrNull ??
        runs.firstOrNull;
    final keepLog = sameProject && selected?.id == state.selectedId;

    emit(
      state.copyWith(
        log: keepLog || selected == null
            ? null
            : await _store.readLog(selected),
        selectedId: selected?.id,
        loading: false,
        runs: runs,
      ),
    );
  }

  Future<void> _onSelectRun(Emitter<HistoryState> emit, SelectRun event) async {
    if (event.id == state.selected?.id || state.isResharing) return;

    emit(
      state.copyWith(selectedId: event.id, reshare: const {}, log: const []),
    );
    final run = state.selected;
    if (run == null) return;

    final log = await _store.readLog(run);
    if (state.selectedId == event.id) emit(state.copyWith(log: log));
  }

  Future<void> _onDeleteRun(Emitter<HistoryState> emit, DeleteRun event) =>
      _store.delete(event.record);

  Future<void> _onClearReshare(
    Emitter<HistoryState> emit,
    ClearReshare event,
  ) async {
    if (!state.isResharing) emit(state.copyWith(reshare: const {}));
  }

  Future<void> _onReshareRun(
    Emitter<HistoryState> emit,
    ReshareRun event,
  ) async {
    if (state.isResharing || event.channels.isEmpty) return;

    var statuses = {
      for (final channel in event.channels)
        channel: const ReshareStatus(stage: .waiting),
    };
    emit(state.copyWith(reshare: statuses));

    final logFilePath = await _store.logPath(event.record) ?? '';
    final emailTheme = ReportHtmlTheme.fromCurrentTheme();

    for (final channel in event.channels) {
      void update(ReshareStatus status) {
        statuses = {...statuses, channel: status};
        if (!emit.isDone) emit(state.copyWith(reshare: statuses));
      }

      final kind = channel.kind;
      if (kind == null) {
        update(
          const ReshareStatus(
            message: 'Posted together with the Google Drive upload.',
            stage: .skipped,
          ),
        );
        continue;
      }

      update(const ReshareStatus(stage: .sending));
      final gate = UploadProgressGate();

      final result = await _reshare.send(
        logger: _ReshareLogger(
          (message) => update(ReshareStatus(stage: .sending, message: message)),
        ),
        onUploadProgress: (progress) {
          if (!gate.allow(progress)) return;
          update(
            ReshareStatus(
              progress: progress.fraction,
              message: progress.panelLabel,
              stage: .sending,
            ),
          );
        },
        logFilePath: logFilePath,
        emailTheme: emailTheme,
        record: event.record,
        config: event.config,
        kind: kind,
      );

      update(
        ReshareStatus(
          stage: switch (result.status) {
            .success => .sent,
            .skipped => .skipped,
            .failed => .failed,
          },
          message: result.message,
        ),
      );
    }
  }
}

final class const _ReshareLogger(final void Function(String message) _onMessage)
    implements DistributionLogger {
  @override
  Future<void> logLine(DistributionResult result) async {
    if (result.message.trim().isNotEmpty) _onMessage(result.message);
  }
}
