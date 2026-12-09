part of 'distribution_config.dart';

/// A tester who can get shared builds. [groups] names the teams they are in,
/// so a release can pick a whole team at once.
class const DistributionEmail({
  final List<String> groups = const [],
  final bool enabled = true,
  required final String email,
  required final String name,
}) extends Equatable {
  factory fromJson(Map<String, dynamic> json) {
    final data = json.at<DistributionEmail>();
    return DistributionEmail(
      groups: data.parse<List<String>>(
        'groups',
        defaultValue: jsonEmptyStringList,
      ),
      enabled: data.parse<bool>('enabled', defaultValue: true),
      email: data.parse<String>('email'),
      name: data.parse<String>('name'),
    );
  }

  bool isIn(String group) => groups.contains(group);

  DistributionEmail copyWith({
    List<String>? groups,
    bool? enabled,
    String? email,
    String? name,
  }) => DistributionEmail(
    enabled: enabled ?? this.enabled,
    groups: groups ?? this.groups,
    email: email ?? this.email,
    name: name ?? this.name,
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'groups': groups,
    'email': email,
    'name': name,
  };

  @override
  List<Object?> get props => [enabled, groups, email, name];

  @override
  String toString() => toJson().toString();

  @override
  bool? get stringify => true;
}

extension TesterGroups on List<DistributionEmail> {
  /// Every group name used by these testers, sorted.
  List<String> get groupNames =>
      {for (final e in this) ...e.groups}.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

  /// Switches on exactly the testers in [group].
  List<DistributionEmail> onlyGroup(String group) => [
    for (final e in this) e.copyWith(enabled: e.isIn(group)),
  ];

  /// Whether exactly the testers in [group] are switched on.
  bool isOnlyGroup(String group) => every((e) => e.enabled == e.isIn(group));
}
