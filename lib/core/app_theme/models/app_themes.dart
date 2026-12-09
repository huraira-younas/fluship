/// Accent colors. Every theme shares the same neutral base; only the
/// accent changes, in a light and a dark shade.
enum AppThemes(
  final String key,
  final String displayName,
  final String lightAccent,
  final String darkAccent,
) {
  indigo('indigo', 'Indigo', '#4f46e5', '#818cf8'),
  github('github', 'GitHub', '#0969da', '#4493f8'),
  nord('nord', 'Nord', '#4c6a92', '#88c0d0'),
  catppuccinMocha('catppuccin_mocha', 'Catppuccin', '#8839ef', '#cba6f7'),
  crimson('crimson', 'Crimson', '#be123c', '#fb7185'),
  teal('teal', 'Teal', '#0f766e', '#2dd4bf');

  static const defaultTheme = indigo;

  static AppThemes? fromKey(String key) {
    if (key.isEmpty) return null;

    for (final theme in AppThemes.values) {
      if (theme.key == key) return theme;
    }

    return null;
  }
}
