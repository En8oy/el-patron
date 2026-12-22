import 'dart:io';

/// Prints the moments that Dart gives to the local times of a year, for
/// checks.kt: each one as if it was in UTC, and then its moment.
void main() {
  for (var minute = 0; minute < 366 * 24 * 60; minute += 10) {
    final local = DateTime.utc(2026, 6, 1, 0, minute);
    final at = DateTime(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
    );
    stdout.writeln(
      '${local.millisecondsSinceEpoch} ${at.millisecondsSinceEpoch}',
    );
  }
}
