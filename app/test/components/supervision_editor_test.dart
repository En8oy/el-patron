import 'package:el_patron/components/problem_notice.dart';
import 'package:el_patron/components/supervision_editor.dart';
import 'package:el_patron/components/supervision_text.dart';
import 'package:el_patron/domain/supervision.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

const ladderParts = [
  Part(reps: 3),
  Part(reps: 4),
  Part(reps: 5),
  Part(reps: 6),
  Part(reps: 7),
];

const ladder = Supervision(
  totalSeconds: 360,
  restSeconds: 15,
  parts: ladderParts,
);

/// The editor only reads its first value, so the host keeps what it reports.
Future<HostState<Supervision>> pump(
  WidgetTester tester,
  Supervision initial, {
  bool showProblems = false,
  Size size = const Size(390, 844),
  double textScale = 1,
  Locale locale = const Locale('en'),
}) => pumpHost<Supervision>(
  tester,
  initial: initial,
  size: size,
  textScale: textScale,
  locale: locale,
  builder: (_, onChanged) => SupervisionEditor(
    initial: initial,
    showProblems: showProblems,
    onChanged: onChanged,
  ),
);

void main() {
  setUpAll(loadTitleFont);

  group('in words', () {
    final en = textsIn('en');
    final es = textsIn('es');

    test('a supervision says its parts and its time', () {
      expect(ladder.summaryIn(en), '5 parts, 6 min');
      expect(ladder.summaryIn(es), '5 partes, 6 min');
      const short = Supervision(parts: [Part(reps: 1, seconds: 45)]);
      expect(short.summaryIn(en), '1 part, 45 s');
      expect(short.summaryIn(es), '1 parte, 45 s');
      const uneven = Supervision(parts: ladderParts, totalSeconds: 390);
      expect(uneven.summaryIn(en), '5 parts, 6 min 30 s');
    });

    test('from an hour on, it says the hours', () {
      for (final (seconds, time) in [
        (3599, '59 min 59 s'),
        (3600, '1 h'),
        (3605, '1 h 5 s'),
        (5400, '1 h 30 min'),
        (4 * 3600, '4 h'),
      ]) {
        final long = Supervision(parts: [Part(reps: 1, seconds: seconds)]);
        expect(long.summaryIn(en), '1 part, $time');
        expect(long.summaryIn(es), '1 parte, $time');
      }
    });

    test('without its times, only the parts', () {
      expect(const Supervision(parts: ladderParts).summaryIn(en), '5 parts');
    });

    test('a part says its name and repetitions', () {
      expect(const Part(reps: 4).textIn(en), '4 reps');
      expect(const Part(reps: 1).textIn(en), '1 rep');
      expect(const Part(name: 'Squats').textIn(en), 'Squats');
      expect(
        const Part(name: 'Squats', reps: 10).textIn(en),
        'Squats, 10 reps',
      );
      expect(const Part(name: ' ', reps: 10).textIn(es), '10 reps');
    });

    test('a clock', () {
      expect([0, 36, 480, 3900].map(clockText), [
        '0:00',
        '0:36',
        '8:00',
        '1:05:00',
      ]);
    });
  });

  testWidgets('shows the time of each part and the total, as they change', (
    tester,
  ) async {
    await pump(tester, ladder);
    for (final time in ['0:36', '0:48', '1:00', '1:12', '1:24']) {
      expect(find.text(time), findsOneWidget, reason: time);
    }
    expect(find.text('In total: 5 parts, 6 min'), findsOneWidget);

    await type(tester, 'Total time, minutes', '11');
    for (final time in ['1:12', '1:36', '2:00', '2:24', '2:48']) {
      expect(find.text(time), findsOneWidget, reason: time);
    }
    expect(find.text('In total: 5 parts, 11 min'), findsOneWidget);
  });

  testWidgets('shows no times while they cannot be known', (tester) async {
    await pump(tester, ladder);
    await type(tester, 'Total time, minutes', '');
    await type(tester, 'Total time, seconds', '');
    expect(find.textContaining(RegExp(r'\d:\d\d')), findsNothing);
    expect(find.text('In total: 5 parts'), findsOneWidget);
    expect(find.byType(ProblemNotice), findsNothing);
  });

  testWidgets('adding an empty part keeps the times and the total', (
    tester,
  ) async {
    await pump(
      tester,
      const Supervision(
        totalSeconds: 600,
        parts: [
          Part(name: 'A', seconds: 120),
          Part(name: 'B'),
          Part(name: 'C'),
        ],
      ),
    );
    expect(find.text('4:00'), findsNWidgets(2));
    await tapOn(tester, find.text('Add a part'));
    expect(find.text('2:00'), findsOneWidget);
    expect(find.text('2:40'), findsNWidgets(3));
    expect(find.text('In total: 4 parts, 10 min'), findsOneWidget);
  });

  testWidgets('a part that gets too little shows how much, by its problem', (
    tester,
  ) async {
    await pump(
      tester,
      const Supervision(
        totalSeconds: 33,
        parts: [
          Part(name: 'A', seconds: 30),
          Part(name: 'B'),
        ],
      ),
      showProblems: true,
    );
    expect(find.text('0:03'), findsOneWidget);
    expect(
      find.text('Part 2 gets less than 5 seconds. Give it more time'),
      findsOneWidget,
    );
    expect(find.text('In total: 2 parts, 33 s'), findsOneWidget);

    await type(tester, 'Total time, seconds', '20');
    expect(find.textContaining(RegExp(r'\d:\d\d')), findsOneWidget);
    expect(find.text('0:30'), findsOneWidget);
    expect(find.text('In total: 2 parts'), findsOneWidget);
  });

  testWidgets('an empty common rest is none, and an own one of 0 is kept', (
    tester,
  ) async {
    final host = await pump(
      tester,
      const Supervision(
        restSeconds: 30,
        parts: [
          Part(name: 'A', seconds: 10),
          Part(name: 'B', seconds: 10),
        ],
      ),
    );
    await type(tester, 'Rest after part 1, seconds', '0');
    expect(host.value.parts.first.restSeconds, 0);
    await type(tester, 'Rest after each part, minutes', '');
    await type(tester, 'Rest after each part, seconds', '');
    expect(host.value.restSeconds, 0);
    expect(textIn(tester, 'Rest after each part, seconds'), '');
  });

  testWidgets('its own time opens with a button, unless it has one', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final host = await pump(
      tester,
      const Supervision(
        totalSeconds: 60,
        parts: [
          Part(name: 'A', restSeconds: 5),
          Part(name: 'B'),
        ],
      ),
    );
    expect(field('Rest after part 1, seconds'), findsOneWidget);
    expect(field('Time of part 2, seconds'), findsNothing);
    await tapOn(tester, find.bySemanticsLabel('Time of its own, part 2'));
    await type(tester, 'Time of part 2, seconds', '20');
    expect(host.value.parts, const [
      Part(name: 'A', restSeconds: 5),
      Part(name: 'B', seconds: 20),
    ]);
    expect(find.text('0:35'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a zero typed as repetitions is a problem, not no repetitions', (
    tester,
  ) async {
    final host = await pump(tester, ladder, showProblems: true);
    await type(tester, 'Repetitions of part 2', '0');
    expect(host.value.parts[1], const Part(reps: 0));
    expect(
      find.text('Part 2 can have from 1 to 10,000 repetitions'),
      findsOneWidget,
    );
    await type(tester, 'Repetitions of part 2', '');
    expect(host.value.parts[1], const Part());
  });

  testWidgets('the first part cannot go up, nor the last one down', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, ladder);
    for (final (label, enabled) in [
      ('Move part 1 up', false),
      ('Move part 1 down', true),
      ('Move part 5 up', true),
      ('Move part 5 down', false),
    ]) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(hasTapAction: enabled),
        reason: label,
      );
    }
    semantics.dispose();
  });

  group('every problem has its place', () {
    for (final (supervision, part, message) in [
      (const Supervision(parts: []), null, 'Add at least one part'),
      (
        Supervision(
          parts: [for (var i = 0; i < 51; i++) const Part(reps: 1, seconds: 5)],
        ),
        null,
        'There can be 50 parts at most. Remove some',
      ),
      (
        const Supervision(parts: [Part(reps: 1, seconds: 5), Part(seconds: 5)]),
        2,
        'Give part 2 a name or repetitions',
      ),
      (
        const Supervision(parts: [Part(reps: 1, seconds: 5), Part(reps: 1)]),
        2,
        'Part 2 has no time. Set the total time, or a time of its own',
      ),
      (
        const Supervision(parts: [Part(reps: 1)], totalSeconds: 4),
        1,
        'Part 1 gets less than 5 seconds. Give it more time',
      ),
      (
        const Supervision(parts: [Part(reps: 1, seconds: 14401)]),
        1,
        'Part 1 takes more than 4 hours. Give it less time',
      ),
      (
        const Supervision(
          parts: [Part(reps: 1, seconds: 5, restSeconds: 14401)],
        ),
        1,
        'The rest after part 1 can be 4 hours at most',
      ),
      (
        const Supervision(
          parts: [Part(reps: 1, seconds: 5)],
          restSeconds: 14401,
        ),
        null,
        'The rest can be 4 hours at most',
      ),
      (
        Supervision(
          parts: [
            for (var i = 0; i < 4; i++) const Part(reps: 1, seconds: 14400),
          ],
        ),
        null,
        'It takes more than 12 hours, with the rests. Give it less time',
      ),
    ]) {
      testWidgets(message, (tester) async {
        await pump(tester, supervision, showProblems: true);
        expect(find.byType(ProblemNotice), findsOneWidget);
        expect(find.text(message), findsOneWidget);
        if (part != null) {
          final top = tester.getTopLeft(find.text(message)).dy;
          double topOf(Finder finder) => tester.getTopLeft(finder).dy;
          expect(top, greaterThan(topOf(find.text('Part $part'))));
          expect(
            top,
            lessThan(topOf(find.bySemanticsLabel('Remove part $part'))),
          );
        }
      });
    }
  });

  for (final (size, scale, locale) in inEveryLanguage(const [
    (Size(320, 568), 1),
    (Size(320, 568), 2),
  ])) {
    final t = textsIn(locale.languageCode);
    testWidgets('fits in ${size.width} px with $scale text in $locale', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(
        tester,
        Supervision(
          totalSeconds: 600,
          restSeconds: 90,
          parts: [
            Part(name: 'Squats' * 8, reps: 10),
            const Part(reps: 12, seconds: 90, restSeconds: 0),
            const Part(),
          ],
        ),
        showProblems: true,
        size: size,
        textScale: scale,
        locale: locale,
      );
      expect(find.text(t.partNameless(3)), findsOneWidget);
      await expectReachableControls(tester);
      await type(tester, t.nameOfPart(3), 'Plank');
      expect(find.byType(ProblemNotice), findsNothing);
      expect(find.text('1:30'), findsOneWidget);
      await expectReachableControls(tester);
      semantics.dispose();
    });
  }
}
