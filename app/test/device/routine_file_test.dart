import 'dart:convert';

import 'package:el_patron/device/routine_file.dart';
import 'package:el_patron/domain/routine_format.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/foundation.dart';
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

/// The chooser of the system, where the person cancels.
class FakeChooser extends FileSelectorPlatform {
  List<XTypeGroup>? asked;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    asked = acceptedTypeGroups;
    return null;
  }
}

/// The only filter that [chooseRoutineFile] asks for on [platform].
Future<XTypeGroup> filterOn(TargetPlatform platform) async {
  final chooser = FakeChooser();
  FileSelectorPlatform.instance = chooser;
  debugDefaultTargetPlatformOverride = platform;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  await chooseRoutineFile();
  return chooser.asked!.single;
}

void main() {
  final system = FileSelectorPlatform.instance;
  tearDown(() => FileSelectorPlatform.instance = system);

  test('offers JSON and text files on Android', () async {
    final filter = await filterOn(TargetPlatform.android);

    expect(filter.mimeTypes, [
      'application/json',
      'text/plain',
      'application/octet-stream',
    ]);
    expect(filter.extensions, isNull);
  });

  test('offers .json files on Linux', () async {
    final filter = await filterOn(TargetPlatform.linux);

    expect(filter.extensions, ['json', 'JSON']);
    expect(filter.mimeTypes, isNull);
  });

  test('gives no file when the person cancels', () async {
    FileSelectorPlatform.instance = FakeChooser();

    expect(await chooseRoutineFile(), isNull);
  });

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
