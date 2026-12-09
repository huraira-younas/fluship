import 'package:intl/intl.dart';

extension RelativeDate on DateTime {
  static final _date = DateFormat('MMM d');

  /// How long ago this was, in words: "just now", "5 min ago", "yesterday".
  String ago([DateTime? now]) {
    final diff = (now ?? DateTime.now()).difference(this);
    return switch (diff) {
      _ when diff.inMinutes < 1 => 'just now',
      _ when diff.inHours < 1 => '${diff.inMinutes} min ago',
      _ when diff.inDays < 1 => '${diff.inHours} h ago',
      _ when diff.inDays == 1 => 'yesterday',
      _ when diff.inDays < 7 => '${diff.inDays} days ago',
      _ => _date.format(this),
    };
  }
}
