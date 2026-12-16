import 'dart:math' as math;

/// How much large text can grow in [room] before its longest word breaks, up to
/// [limit]. That word is [longest] wide at the normal size. Each place says the
/// longest of the app's own words that it shows, in any language: the names that
/// people write can be longer, and wrap anywhere.
double growthIn(
  double room, {
  required double longest,
  double limit = double.infinity,
}) => math.max(1, math.min(limit, room / longest));
