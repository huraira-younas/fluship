part of 'history_bloc.dart';

enum ReshareStage {
  waiting,
  sending,
  sent,
  skipped,
  failed;

  bool get isOpen => this == .waiting || this == .sending;
}

/// Where one channel of a reshare is.
final class const ReshareStatus({
  required final ReshareStage stage,
  final String message = '',
  final double? progress,
}) extends Equatable {
  @override
  List<Object?> get props => [stage, message, progress];
}

class const HistoryState({
  required final List<RunRecord> runs,
  final Map<ReleaseChannel, ReshareStatus> reshare = const {},
  final List<ConsoleLine> log = const [],
  final String? selectedId,
  final String? project,
  super.loading = false,
  super.error,
}) extends BaseBlocState {
  factory empty() => const HistoryState(runs: []);

  /// The run shown in detail: the one picked, else the newest.
  RunRecord? get selected =>
      runs.where((run) => run.id == selectedId).firstOrNull ?? runs.firstOrNull;

  bool get isResharing => reshare.values.any((status) => status.stage.isOpen);

  @override
  HistoryState copyWith({
    Map<ReleaseChannel, ReshareStatus>? reshare,
    List<ConsoleLine>? log,
    List<RunRecord>? runs,
    String? selectedId,
    CustomState? error,
    String? project,
    bool? loading,
  }) => HistoryState(
    selectedId: selectedId ?? this.selectedId,
    reshare: reshare ?? this.reshare,
    project: project ?? this.project,
    loading: loading ?? this.loading,
    runs: runs ?? this.runs,
    log: log ?? this.log,
    error: error,
  );

  @override
  List<Object?> get props => [
    selectedId,
    reshare,
    project,
    loading,
    error,
    runs,
    log,
  ];
}
