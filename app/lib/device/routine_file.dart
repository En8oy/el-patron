import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

import '../domain/routine_format.dart';

export 'package:file_selector/file_selector.dart' show XFile;

/// Asks the person for a file. Null when they cancel. Throws an [Exception]
/// when the chosen file cannot be opened.
typedef ChooseFile = Future<XFile?> Function();

/// The chooser of the system, for a file with a routine. Null when the person
/// cancels. Throws an [Exception] when the chosen file cannot be opened, as
/// Android does when it cannot read it.
Future<XFile?> chooseRoutineFile() => openFile(
  acceptedTypeGroups: [
    // Android filters by type, and other apps send JSON as any of these.
    if (defaultTargetPlatform == TargetPlatform.android)
      const XTypeGroup(
        label: 'JSON',
        mimeTypes: [
          'application/json',
          'text/plain',
          'application/octet-stream',
        ],
      )
    else
      // Linux matches the case of the extension.
      const XTypeGroup(label: 'JSON', extensions: ['json', 'JSON']),
  ],
);

/// The routine in [file], or why it has none. Throws an [Exception] when it
/// cannot be opened.
Future<ReadResult> readRoutineFile(XFile file) async {
  // On PC this comes before reading, so that a huge file never fills the memory.
  // On Android the chooser has already read it.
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
