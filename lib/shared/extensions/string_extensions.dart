import 'package:intl/intl.dart';

extension StringX on String {
  bool get isNullOrEmpty => trim().isEmpty;
  String get capitalize {
    return isEmpty ? this : '${this[0].toUpperCase()}${substring(1)}';
  }

  String get normalize => split("\n").join(" ").trim();

  /// Up to two capital letters from the first words, e.g. "Bazaar Shop" → "BS".
  String get initials {
    final words = trim().split(RegExp(r'[\s_\-]+')).where((w) => w.isNotEmpty);
    return words.take(2).map((w) => w[0].toUpperCase()).join();
  }

  String get formatTime {
    if (isEmpty) return this;
    try {
      final parts = split(':');
      if (parts.length < 2) return this;
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      final dateTime = DateTime(2024, 1, 1, hour, minute);
      return DateFormat('h:mm a').format(dateTime);
    } catch (_) {
      return this;
    }
  }
}
