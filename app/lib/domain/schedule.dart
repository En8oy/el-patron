import 'package:collection/collection.dart';

/// A time of day on the device's clock, without a date or zone.
class ClockTime implements Comparable<ClockTime> {
  const ClockTime(this.hour, this.minute)
    : assert(hour >= 0 && hour < 24),
      assert(minute >= 0 && minute < 60);

  factory ClockTime.fromMinutes(int minutes) =>
      ClockTime(minutes ~/ 60, minutes % 60);

  final int hour;
  final int minute;

  /// Minutes since midnight.
  int get minutes => hour * 60 + minute;

  @override
  int compareTo(ClockTime other) => minutes.compareTo(other.minutes);

  @override
  bool operator ==(Object other) =>
      other is ClockTime && other.minutes == minutes;

  @override
  int get hashCode => minutes.hashCode;

  @override
  String toString() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

/// A span of the day, from [from] to [to] inclusive.
class Window {
  const Window(this.from, this.to);

  final ClockTime from;
  final ClockTime to;

  @override
  bool operator ==(Object other) =>
      other is Window && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);
}

/// How often alerts happen during a day.
sealed class Frequency {
  const Frequency();
}

/// At the listed times.
class ExactTimes extends Frequency {
  const ExactTimes(this.times);

  final List<ClockTime> times;

  @override
  bool operator ==(Object other) =>
      other is ExactTimes &&
      const ListEquality<ClockTime>().equals(other.times, times);

  @override
  int get hashCode => const ListEquality<ClockTime>().hash(times);
}

/// Every [minutes] minutes, starting at the window's start.
class Every extends Frequency {
  const Every(this.minutes, {this.window});

  final int minutes;
  final Window? window;

  @override
  bool operator ==(Object other) =>
      other is Every && other.minutes == minutes && other.window == window;

  @override
  int get hashCode => Object.hash(minutes, window);
}

/// [count] times, spread evenly from the window's start to its end.
class TimesPerDay extends Frequency {
  const TimesPerDay(this.count, {this.window});

  final int count;
  final Window? window;

  @override
  bool operator ==(Object other) =>
      other is TimesPerDay && other.count == count && other.window == window;

  @override
  int get hashCode => Object.hash(count, window);
}

/// A span of the day that entries inside it can borrow days and window from.
/// It is due once, at its start.
class Block extends Frequency {
  const Block(this.window);

  final Window window;

  @override
  bool operator ==(Object other) => other is Block && other.window == window;

  @override
  int get hashCode => window.hashCode;
}

class Schedule {
  const Schedule({
    required this.weekdays,
    required this.frequency,
    this.reminderMinutes,
  });

  /// 1 (Monday) to 7 (Sunday). Empty inside a block means the block's days.
  final Set<int> weekdays;
  final Frequency frequency;
  final int? reminderMinutes;

  /// Whether it lacks days or a window, which its block gives.
  bool get borrows =>
      weekdays.isEmpty ||
      switch (frequency) {
        Every(:final window) || TimesPerDay(:final window) => window == null,
        ExactTimes() || Block() => false,
      };

  /// This entry with the days and window it lacks taken from [block].
  Schedule within(Schedule? block) {
    if (block == null) return this;
    final blockWindow = switch (block.frequency) {
      Block(:final window) => window,
      _ => null,
    };
    return Schedule(
      weekdays: weekdays.isEmpty ? block.weekdays : weekdays,
      frequency: switch (frequency) {
        Every(:final minutes, window: null) => Every(
          minutes,
          window: blockWindow,
        ),
        TimesPerDay(:final count, window: null) => TimesPerDay(
          count,
          window: blockWindow,
        ),
        _ => frequency,
      },
      reminderMinutes: reminderMinutes,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Schedule &&
      const SetEquality<int>().equals(other.weekdays, weekdays) &&
      other.frequency == frequency &&
      other.reminderMinutes == reminderMinutes;

  @override
  int get hashCode => Object.hash(
    const SetEquality<int>().hash(weekdays),
    frequency,
    reminderMinutes,
  );
}

enum ScheduleProblem { noDays, noTimes, noWindow, windowBackwards, tooOften }

const _minimumGapMinutes = 5;

/// What is wrong with [schedule]. [insideBlock] means the days and window may
/// be left empty because the block provides them.
List<ScheduleProblem> validate(Schedule schedule, {bool insideBlock = false}) {
  final problems = <ScheduleProblem>[];
  if (schedule.weekdays.isEmpty && !insideBlock) {
    problems.add(ScheduleProblem.noDays);
  }
  final frequency = schedule.frequency;
  final Window? window;
  switch (frequency) {
    case ExactTimes(:final times):
      window = null;
      if (times.isEmpty) problems.add(ScheduleProblem.noTimes);
      final sorted = timesFor(frequency);
      for (var i = 1; i < sorted.length; i++) {
        if (sorted[i].minutes - sorted[i - 1].minutes < _minimumGapMinutes) {
          problems.add(ScheduleProblem.tooOften);
          break;
        }
      }
    case Every(:final minutes, window: final w):
      window = w;
      if (minutes < _minimumGapMinutes) problems.add(ScheduleProblem.tooOften);
    case TimesPerDay(:final count, window: final w):
      window = w;
      if (count < 1) problems.add(ScheduleProblem.noTimes);
    case Block(window: final w):
      window = w;
  }
  if (window == null) {
    if (frequency is! ExactTimes && !insideBlock) {
      problems.add(ScheduleProblem.noWindow);
    }
    return problems;
  }
  final span = window.to.minutes - window.from.minutes;
  if (span <= 0) {
    problems.add(ScheduleProblem.windowBackwards);
  } else if (frequency is TimesPerDay &&
      frequency.count > 1 &&
      span < _minimumGapMinutes * (frequency.count - 1)) {
    problems.add(ScheduleProblem.tooOften);
  }
  return problems;
}

/// The times of day a frequency alerts at, sorted and without duplicates.
/// Throws [StateError] when the window is missing: resolve the block first.
List<ClockTime> timesFor(Frequency frequency) {
  switch (frequency) {
    case ExactTimes(:final times):
      return (times.toSet().toList()..sort());
    case Every(:final minutes, :final window):
      final w = _windowOf(frequency, window);
      if (minutes < 1) throw StateError('Every needs a positive interval');
      return [
        for (var m = w.from.minutes; m <= w.to.minutes; m += minutes)
          ClockTime.fromMinutes(m),
      ];
    case TimesPerDay(:final count, :final window):
      final w = _windowOf(frequency, window);
      if (count < 1) return [];
      if (count == 1) return [w.from];
      final span = w.to.minutes - w.from.minutes;
      return [
        for (var i = 0; i < count; i++)
          ClockTime.fromMinutes(
            w.from.minutes + (i * span / (count - 1)).round(),
          ),
      ];
    case Block(:final window):
      return [window.from];
  }
}

Window _windowOf(Frequency frequency, Window? window) =>
    window ?? (throw StateError('$frequency has no window'));

/// The moments [schedule] alerts on [day], in the device's local time.
/// A time the clock skips that day happens once, just after the change.
List<DateTime> dueOn(Schedule schedule, DateTime day) {
  if (!schedule.weekdays.contains(day.weekday)) return [];
  final moments = {
    for (final t in timesFor(schedule.frequency))
      DateTime(day.year, day.month, day.day, t.hour, t.minute),
  };
  return moments.toList()..sort();
}
