import 'package:fluship/shared/extensions/date_extensions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 9, 12);

  test('says how long ago a time was', () {
    expect(now.subtract(const Duration(seconds: 20)).ago(now), 'just now');
    expect(now.subtract(const Duration(minutes: 5)).ago(now), '5 min ago');
    expect(now.subtract(const Duration(hours: 3)).ago(now), '3 h ago');
    expect(now.subtract(const Duration(days: 1)).ago(now), 'yesterday');
    expect(now.subtract(const Duration(days: 4)).ago(now), '4 days ago');
    expect(DateTime(2026, 11, 2).ago(now), 'Nov 2');
  });
}
