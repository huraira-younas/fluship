import 'package:fluship/core/host_platform.dart';
import 'package:fluship/core/json_parser/exports.dart';

import 'base_config.dart';

final class IosConfigModel extends BaseConfig {
  // In-body form: `HostPlatform.isMacOS` keeps this constructor from being const,
  // and `prefer_const_constructors_in_immutables` misfires on a primary one.
  new({this.swiftPackages = false, this.buildIpa = false, bool enabled = true})
    : super(enabled: HostPlatform.isMacOS ? enabled : false);

  final bool swiftPackages;
  final bool buildIpa;

  factory fromJson(Map<String, dynamic>? json) {
    if (json == null) return IosConfigModel();

    final data = json.at<IosConfigModel>();
    return IosConfigModel(
      swiftPackages: data.parse<bool>(
        // Profiles saved while this step ran `pod install` hold `podClean`.
        defaultValue: data.parse<bool>('podClean', defaultValue: false),
        'swiftPackages',
      ),
      buildIpa: data.parse<bool>('buildIpa', defaultValue: false),
      enabled: data.parse<bool>('enabled', defaultValue: true),
    );
  }

  @override
  IosConfigModel copyWith({
    bool? swiftPackages,
    bool? buildIpa,
    bool? enabled,
  }) {
    return IosConfigModel(
      swiftPackages: swiftPackages ?? this.swiftPackages,
      buildIpa: buildIpa ?? this.buildIpa,
      enabled: enabled ?? this.enabled,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    'swiftPackages': swiftPackages,
    'buildIpa': buildIpa,
    'enabled': enabled,
  };

  @override
  List<Object?> get props => [swiftPackages, buildIpa, enabled];

  @override
  String toString() => toJson().toString();

  @override
  bool? get stringify => true;
}
