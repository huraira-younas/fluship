part of 'pipeline_bloc.dart';

sealed class const PipelineEvent({
  required super.name,
  super.onError,
  super.onSuccess,
}) extends BaseBlocEvent;

/// Starts a release. With [resume], steps the last failed or cancelled run
/// finished are kept instead of run again.
class const RunPipeline({
  final bool resume = false,
  super.onError,
  super.onSuccess,
}) extends PipelineEvent {
  this : super(name: 'Run_Pipeline');

  @override
  Map<String, dynamic> toJson() => {'resume': resume};
}

class const CancelPipeline({super.onError, super.onSuccess})
    extends PipelineEvent {
  this : super(name: 'Cancel_Pipeline');

  @override
  Map<String, dynamic> toJson() => {};
}

class const RemovePipelineStep(
  final int index, {
  super.onError,
  super.onSuccess,
}) extends PipelineEvent {
  this : super(name: 'Remove_Pipeline_Step');

  @override
  Map<String, dynamic> toJson() => {'index': index};
}

class const DismissPipelinePanel({super.onError, super.onSuccess})
    extends PipelineEvent {
  this : super(name: 'Dismiss_Pipeline_Panel');

  @override
  Map<String, dynamic> toJson() => {};
}
