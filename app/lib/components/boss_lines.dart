import '../l10n/texts.dart';

/// The moments in which El Patrón has something to say: those of a supervision,
/// and an alert.
enum BossMood { start, part, rest, hurry, insist, end, alert }

/// What he can say in each moment. Every one has as many lines.
List<String> bossLines(BossMood mood, AppTexts t) => switch (mood) {
  BossMood.start => [t.bossStart1, t.bossStart2, t.bossStart3],
  BossMood.part => [t.bossPart1, t.bossPart2, t.bossPart3],
  BossMood.rest => [t.bossRest1, t.bossRest2, t.bossRest3],
  BossMood.hurry => [t.bossHurry1, t.bossHurry2, t.bossHurry3],
  BossMood.insist => [t.bossInsist1, t.bossInsist2, t.bossInsist3],
  BossMood.end => [t.bossEnd1, t.bossEnd2, t.bossEnd3],
  BossMood.alert => [t.bossAlert1, t.bossAlert2, t.bossAlert3],
};

const bossLineCount = 3;
