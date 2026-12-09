class const ConsoleLimits._() {
  static const maxLineLength = 256 * 1024;

  /// Output is stored one line per output line, and the saved run log
  /// comes from the session, so this holds a whole release.
  static const maxLinesPerSession = 20000;
  static const maxCommandHistory = 50;
  static const flushIntervalMs = 48;
  static const maxSessions = 3;
}
