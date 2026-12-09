import 'package:fluship/core/json_parser/exports.dart';

import 'base_config.dart';

final class const PostGitModel({
  final bool postCommit = false,
  final bool postPush = false,
  final bool tag = false,
  super.enabled = true,
  super.commitMessage,
  super.targetBranch,
}) extends GitBaseConfig {
  @override
  PostGitModel copyWith({
    String? commitMessage,
    String? targetBranch,
    bool? postCommit,
    bool? postPush,
    bool? enabled,
    bool? tag,
  }) => PostGitModel(
    commitMessage: commitMessage ?? super.commitMessage,
    targetBranch: targetBranch ?? super.targetBranch,
    postCommit: postCommit ?? this.postCommit,
    postPush: postPush ?? this.postPush,
    tag: tag ?? this.tag,
    enabled: enabled ?? this.enabled,
  );

  factory fromJson(Map<String, dynamic>? json) {
    if (json == null) return const PostGitModel();

    final data = json.at<PostGitModel>();
    return PostGitModel(
      postCommit: data.parse<bool>('post_commit', defaultValue: false),
      postPush: data.parse<bool>('post_push', defaultValue: false),
      tag: data.parse<bool>('tag', defaultValue: false),
      enabled: data.parse<bool>('enabled', defaultValue: true),
      commitMessage: data.parse<String?>('commit_message'),
      targetBranch: data.parse<String?>('target_branch'),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    'commit_message': commitMessage,
    'target_branch': targetBranch,
    'post_commit': postCommit,
    'post_push': postPush,
    'tag': tag,
    'enabled': enabled,
  };

  @override
  List<Object?> get props => [
    commitMessage,
    targetBranch,
    postCommit,
    postPush,
    enabled,
    tag,
  ];

  @override
  String toString() => toJson().toString();

  @override
  bool? get stringify => true;
}
