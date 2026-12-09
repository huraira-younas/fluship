part of 'history_bloc.dart';

sealed class const HistoryEvent({
  required super.name,
  super.onError,
  super.onSuccess,
}) extends BaseBlocEvent;

/// Loads the runs of [project], or clears the history when it is null.
class const LoadHistory({
  required final String? project,
  super.onError,
  super.onSuccess,
}) extends HistoryEvent {
  this : super(name: 'Load_History');

  @override
  Map<String, dynamic> toJson() => {'project': project};
}

class const SelectRun(final String id, {super.onError, super.onSuccess})
    extends HistoryEvent {
  this : super(name: 'Select_Run');

  @override
  Map<String, dynamic> toJson() => {'id': id};
}

class const DeleteRun(final RunRecord record, {super.onError, super.onSuccess})
    extends HistoryEvent {
  this : super(name: 'Delete_Run');

  @override
  Map<String, dynamic> toJson() => {'id': record.id};
}

/// Sends [record]'s files to [channels] again, in order, using [config].
class const ReshareRun({
  required final DistributionConfigModel config,
  required final List<ReleaseChannel> channels,
  required final RunRecord record,
  super.onError,
  super.onSuccess,
}) extends HistoryEvent {
  this : super(name: 'Reshare_Run');

  @override
  Map<String, dynamic> toJson() => {
    'channels': [for (final channel in channels) channel.name],
    'id': record.id,
  };
}

class const ClearReshare({super.onError, super.onSuccess})
    extends HistoryEvent {
  this : super(name: 'Clear_Reshare');

  @override
  Map<String, dynamic> toJson() => {};
}
