import 'package:flutter/widgets.dart';

import '../components/play_dialog.dart';
import '../components/single_write.dart';
import '../data/routine_repository.dart';
import '../domain/routine.dart';
import '../l10n/texts.dart';

/// For pages that play and pause routines.
mixin PlayActions<T extends StatefulWidget> on SingleWrite<T> {
  RoutineRepository get routines;
  DateTime Function() get now;

  /// Asks how long, and plays [routine].
  Future<void> play(Routine routine) =>
      write(context.texts.routineNotPlayed, () async {
        final choice = await askHowLong(context, name: routine.name, now: now);
        if (choice == null) return;
        await routines.play(routine.id, until: choice.until);
      });

  Future<void> pause() => write(context.texts.routineNotPaused, routines.pause);
}
