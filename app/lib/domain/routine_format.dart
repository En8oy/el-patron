import 'dart:convert';

import 'package:collection/collection.dart';

import 'id.dart';
import 'routine.dart';
import 'schedule.dart';
import 'supervision.dart';
import 'task.dart';

part 'routine_format_fields.dart';
part 'routine_format_reader.dart';
part 'routine_format_writer.dart';

// The standard format to share routines. docs/routine-format.md explains it: a
// change here needs one there, and a higher version when apps that do not know
// it would misunderstand a file.

const _format = 'el-patron-routine';
const _version = 1;

/// The most a file may weigh.
const maxRoutineBytes = 1024 * 1024;
const _maxProblems = 100;
const _maxTasks = 200;
const _maxTexts = 50;
const _maxNameLength = 200;
const _maxTextLength = 1000;

/// For goals, repetitions and how often a task alerts.
const _maxAmount = 10000;
const _minGapMinutes = 5;
const _maxReminderMinutes = 24 * 60;
const _maxParts = 50;
const _minPartSeconds = 5;
const _maxPartSeconds = 4 * 3600;
const _maxRestSeconds = 4 * 3600;
const _maxTotalSeconds = 12 * 3600;

/// The names of the days, from 1 (Monday) to 7 (Sunday).
const _days = {
  'mon': 1,
  'tue': 2,
  'wed': 3,
  'thu': 4,
  'fri': 5,
  'sat': 6,
  'sun': 7,
};

const _types = {
  'study': TaskType.study,
  'exercise': TaskType.exercise,
  'other': TaskType.other,
};

const _closings = {
  'requiredNote': Closing.requiredNote,
  'optionalNote': Closing.optionalNote,
  'quantity': Closing.quantity,
};

const _alerts = {
  'fullScreen': AlertStyle.fullScreen,
  'notification': AlertStyle.notification,
};

const _timeEndings = {
  'advance': WhenTimeEnds.advance,
  'wait': WhenTimeEnds.wait,
};

enum FormatIssue {
  notJson,
  tooLarge,
  notARoutine,
  newerVersion,
  missing,
  wrongType,
  unknownValue,
  outOfRange,
  tooLong,
  tooMany,
  notAllowedHere,
  badSchedule,
  badSupervision,
}

/// Something to correct in a file.
class FormatProblem {
  const FormatProblem(this.place, this.issue, this.detail);

  /// Such as `tasks[1].supervision.parts[0].seconds`, or empty for the whole
  /// file.
  final String place;
  final FormatIssue issue;

  /// How to correct it, in English, for a person or an AI. It never repeats
  /// the text of the file, which can be long or hostile.
  final String detail;
}

sealed class ReadResult {
  const ReadResult();
}

class ReadRoutine extends ReadResult {
  const ReadRoutine(this.routine);

  final Routine routine;
}

class NotRead extends ReadResult {
  const NotRead(this.problems, {this._total});

  /// The first 100 at most.
  final List<FormatProblem> problems;

  final int? _total;

  /// How many there are in all, also those that [problems] leaves out.
  int get total => _total ?? problems.length;
}

sealed class WriteResult {
  const WriteResult();
}

class WrittenRoutine extends WriteResult {
  const WrittenRoutine(this.text);

  final String text;
}

class NotWritten extends WriteResult {
  const NotWritten(this.problems);

  /// Their places are the ones of the file that would have been written.
  final List<FormatProblem> problems;
}

/// The routine that [text] describes, new and with new tasks, or everything
/// wrong with it. It never throws, whatever the text is.
ReadResult readRoutine(String text) => _Reader().read(text);

/// The file that describes [routine], whole or only what is due on some
/// [weekdays], from 1 (Monday) to 7 (Sunday).
WriteResult writeRoutine(Routine routine, {Set<int>? weekdays}) {
  final text = _Writer(routine, weekdays).write();
  // So that it never gives a file that the app refuses.
  return switch (readRoutine(text)) {
    ReadRoutine() => WrittenRoutine(text),
    NotRead(:final problems) => NotWritten(problems),
  };
}
