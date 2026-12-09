/// Semantic version bumps offered as one-click choices.
enum VersionBump {
  patch,
  minor,
  major;

  String get label => switch (this) {
    .patch => 'Patch',
    .minor => 'Minor',
    .major => 'Major',
  };

  /// [version] with this part raised and the parts after it reset, or null
  /// when [version] is not `major.minor.patch`.
  String? apply(String version) {
    final parts = version.trim().split('.').map(int.tryParse).toList();
    if (parts case [final int major, final int minor, final int patch]) {
      return switch (this) {
        .patch => '$major.$minor.${patch + 1}',
        .minor => '$major.${minor + 1}.0',
        .major => '${major + 1}.0.0',
      };
    }
    return null;
  }
}
