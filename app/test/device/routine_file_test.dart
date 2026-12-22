import 'dart:convert';
import 'dart:typed_data';

import 'package:el_patron/device/routine_file.dart';
import 'package:el_patron/domain/routine_format.dart';
import 'package:flutter_test/flutter_test.dart';

const valid = '{"format":"el-patron-routine","version":1,"name":"Mañana"}';

XFile fileOf(List<int> bytes) => XFile.fromData(Uint8List.fromList(bytes));

FormatIssue issueOf(ReadResult r) => (r as NotRead).problems.single.issue;

/// Says it is too large, and must not be read.
class LargeFile extends Fake implements XFile {
  @override
  Future<int> length() async => maxRoutineBytes + 1;

  @override
  Future<Uint8List> readAsBytes() => fail('it was read');
}

void main() {
  test('reads a routine in UTF-8', () async {
    final result = await readRoutineFile(fileOf(utf8.encode(valid)));

    expect((result as ReadRoutine).routine.name, 'Mañana');
  });

  test('reads one with a byte order mark', () async {
    final result = await readRoutineFile(
      fileOf([0xEF, 0xBB, 0xBF, ...utf8.encode(valid)]),
    );

    expect((result as ReadRoutine).routine.name, 'Mañana');
  });

  test('refuses what is not text', () async {
    final result = await readRoutineFile(fileOf([0xFF, 0xD8, 0xFF, 0xE0]));

    expect(issueOf(result), FormatIssue.notJson);
    expect((result as NotRead).problems.single.place, isEmpty);
  });

  test('refuses an empty file', () async {
    expect(issueOf(await readRoutineFile(fileOf([]))), FormatIssue.notJson);
  });

  test('refuses a large one without reading it', () async {
    expect(issueOf(await readRoutineFile(LargeFile())), FormatIssue.tooLarge);
  });

  test('throws an Exception when the file is gone', () async {
    await expectLater(
      readRoutineFile(XFile('/nowhere/routine.json')),
      throwsA(isA<Exception>()),
    );
  });
}
