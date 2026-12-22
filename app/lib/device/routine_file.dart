import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

import '../domain/routine_format.dart';

export 'package:file_selector/file_selector.dart' show XFile;

/// Asks the person for a file. Null when they cancel.
typedef ChooseFile = Future<XFile?> Function();

/// The chooser of the system, for a file with a routine.
Future<XFile?> chooseRoutineFile() => openFile(
  // Other Android apps often send JSON with another type, so it takes any file.
  acceptedTypeGroups: [
    if (defaultTargetPlatform != TargetPlatform.android)
      const XTypeGroup(label: 'JSON', extensions: ['json']),
  ],
);

/// The routine in [file], or why it has none. Throws an [Exception] when it
/// cannot be opened.
Future<ReadResult> readRoutineFile(XFile file) async {
  // Before reading it, so that a huge file never fills the memory.
  if (await file.length() > maxRoutineBytes) {
    return const NotRead([
      FormatProblem(
        '',
        FormatIssue.tooLarge,
        'must have at most $maxRoutineBytes bytes',
      ),
    ]);
  }
  final bytes = await file.readAsBytes();
  final String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    return const NotRead([
      FormatProblem('', FormatIssue.notJson, 'must be JSON in UTF-8'),
    ]);
  }
  return readRoutine(text);
}
