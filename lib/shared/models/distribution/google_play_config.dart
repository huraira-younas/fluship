part of 'distribution_config.dart';

enum PlayStoreDistribution {
  production,
  internal;

  String get label => switch (this) {
    .production => 'Production',
    .internal => 'Internal testing',
  };

  static PlayStoreDistribution? fromString(String? value) => switch (value) {
    'production' => .production,
    'internal' => .internal,
    _ => null,
  };
}

class const GooglePlayConsoleConfig({
  final PlayStoreDistribution? distribution,
  final String? packageName,
  final String? saJsonPath,
}) extends Equatable {
  bool get canSend => hasCreds(saJsonPath) && hasCreds(packageName);

  GooglePlayConsoleConfig copyWith({
    PlayStoreDistribution? distribution,
    bool clearDistribution = false,
    String? packageName,
    String? saJsonPath,
  }) => GooglePlayConsoleConfig(
    distribution: clearDistribution ? null : distribution ?? this.distribution,
    packageName: packageName ?? this.packageName,
    saJsonPath: saJsonPath ?? this.saJsonPath,
  );

  factory fromJson(Map<String, dynamic> json) {
    final data = json.at<GooglePlayConsoleConfig>();
    return GooglePlayConsoleConfig(
      distribution: .fromString(data.parse<String?>('distribution')),
      packageName: data.parse<String?>('packageName'),
      saJsonPath: data.parse<String?>('saJsonPath'),
    );
  }

  Map<String, dynamic> toJson() => {
    'distribution': distribution?.name,
    'packageName': packageName,
    'saJsonPath': saJsonPath,
  };
  @override
  String toString() => toJson().toString();

  @override
  bool? get stringify => true;

  @override
  List<Object?> get props => [distribution, packageName, saJsonPath];
}
