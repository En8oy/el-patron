import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute, Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/boss.dart';
import '../components/column_wrap.dart';
import '../components/confirm_dialog.dart';
import '../components/empty_state.dart';
import '../components/import_dialog.dart';
import '../components/name_dialog.dart';
import '../components/playing_builder.dart';
import '../components/playing_text.dart';
import '../components/problem_notice.dart';
import '../components/growing_button.dart';
import '../components/screen_band.dart';
import '../components/single_write.dart';
import '../components/surface.dart';
import '../components/tag.dart';
import '../components/task_row.dart';
import '../data/routine_repository.dart';
import '../data/task_repository.dart';
import '../device/routine_file.dart';
import '../domain/activation.dart';
import '../domain/id.dart';
import '../domain/playing.dart';
import '../domain/routine.dart';
import '../domain/routine_format.dart';
import '../l10n/texts.dart';
import 'play_actions.dart';
import 'routine_screen.dart';

/// Every weekly plan of the person, to create, import, open, copy and delete
/// them.
class RoutinesScreen extends StatefulWidget {
  const RoutinesScreen({
    super.key,
    required this.tasks,
    required this.routines,
    required this.now,
    this.chooseFile = chooseRoutineFile,
  });

  final TaskRepository tasks;
  final RoutineRepository routines;
  final DateTime Function() now;
  final ChooseFile chooseFile;

  @override
  State<RoutinesScreen> createState() => RoutinesScreenState();
}

class RoutinesScreenState extends State<RoutinesScreen>
    with SingleWrite, PlayActions {
  @override
  RoutineRepository get routines => widget.routines;

  @override
  DateTime Function() get now => widget.now;

  /// The routines of the person, as last listed.
  List<Routine> _latest = const [];

  void _open(String id) {
    if (isBusy || !mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RoutineScreen(
          tasks: widget.tasks,
          routines: widget.routines,
          routineId: id,
          now: widget.now,
        ),
      ),
    );
  }

  Future<void> _create() async {
    final id = await write(context.texts.routineNotCreated, () async {
      final name = await askName(
        context,
        title: context.texts.nameRoutine,
        action: context.texts.create,
      );
      if (name == null) return null;
      final routine = Routine(id: newId(), name: name, entries: const []);
      await widget.routines.save(routine);
      return routine.id;
    });
    if (id != null) _open(id);
  }

  /// Reads a routine from a file.
  Future<void> _import() async {
    final result = await write(context.texts.fileNotOpened, () async {
      final file = await widget.chooseFile();
      return file == null ? null : await readRoutineFile(file);
    });
    if (!mounted) return;
    switch (result) {
      case ReadRoutine(:final routine):
        await _add(routine);
      case final NotRead refused:
        await showNotRead(context, refused);
      case null:
    }
  }

  /// Saves [routine], read from a file, if the person wants it.
  Future<void> _add(Routine routine) async {
    final id = await write(context.texts.routineNotImported, () async {
      String plain(Routine routine) => routine.name.trim().toLowerCase();
      final wanted = await askImport(
        context,
        routine,
        nameTaken: _latest.any((other) => plain(other) == plain(routine)),
      );
      if (!wanted) return null;
      await widget.routines.add(routine);
      return routine.id;
    });
    if (id != null) _open(id);
  }

  Future<void> _duplicate(Routine routine) async {
    final id = await write(context.texts.routineNotDuplicated, () async {
      final name = await askName(
        context,
        title: context.texts.nameCopy,
        initial: context.texts.copyOf(routine.name),
        action: context.texts.duplicate,
      );
      if (name == null) return null;
      return widget.routines.duplicate(routine.id, name: name);
    });
    if (id != null) _open(id);
  }

  Future<void> _delete(Routine routine, PlayingNow data) =>
      write(context.texts.routineNotDeleted, () async {
        final texts = context.texts;
        final now = widget.now();
        final plays = activeAt(data.history, now)?.routineId == routine.id;
        final next = returnAfter(data.history, [
          for (final other in data.routines)
            if (other.id != routine.id) other,
        ], now);
        final confirmed = await confirm(
          context,
          title: texts.deleteQuestion(routine.name),
          message: [
            if (plays) deletingPlayingText(routine, next, now: now, t: texts),
            texts.deletingRoutine,
          ].join('\n\n'),
          action: texts.delete,
          cancel: texts.keepIt,
        );
        if (confirmed) await widget.routines.delete(routine.id);
      });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShadTheme.of(context).colorScheme.background,
    body: PlayingBuilder(
      routines: widget.routines,
      now: widget.now,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (snapshot.hasError) {
          return _page(ProblemNotice(context.texts.routinesNotOpened));
        }
        if (data == null) {
          return _page(
            Text(
              context.texts.openingRoutines,
              style: ShadTheme.of(context).textTheme.p,
            ),
          );
        }
        final (:now, :routines, history: _, :playing) = data;
        _latest = routines;
        if (routines.isEmpty) {
          return _page(
            EmptyState(
              temper: BossTemper.suspicious,
              title: context.texts.bossWantsAPlan,
              message: context.texts.bossWantsAPlanHint,
              action: context.texts.createRoutine,
              onAction: _create,
              more: GrowingButton(
                label: context.texts.importRoutine,
                icon: LucideIcons.upload,
                large: true,
                onPressed: _import,
              ),
            ),
          );
        }
        return _page(
          ColumnWrap(
            runGap: 16,
            children: [
              for (final routine in routines)
                _RoutineRow(
                  key: ValueKey(routine.id),
                  routine: routine,
                  playing: routine.id == playing?.routine.id
                      ? playing!.duration(now, context.texts)
                      : null,
                  onPlay: () => play(routine),
                  onPause: pause,
                  onOpen: () => _open(routine.id),
                  onDuplicate: () => _duplicate(routine),
                  onDelete: () => _delete(routine, data),
                ),
            ],
          ),
          actions: [
            (
              label: context.texts.importRoutine,
              icon: LucideIcons.upload,
              onPressed: _import,
            ),
            (
              label: context.texts.newRoutine,
              icon: LucideIcons.plus,
              onPressed: _create,
            ),
          ],
          overhang: TaskRow.overhang,
        );
      },
    ),
  );

  Widget _page(
    Widget child, {
    List<BandAction> actions = const [],
    double overhang = 0,
  }) => BandPage(
    title: context.texts.routines,
    actions: actions,
    overhang: overhang,
    child: child,
  );
}

class _RoutineRow extends StatelessWidget {
  const _RoutineRow({
    super.key,
    required this.routine,
    required this.playing,
    required this.onPlay,
    required this.onPause,
    required this.onOpen,
    required this.onDuplicate,
    required this.onDelete,
  });

  final Routine routine;

  /// How long it plays, or null when it does not.
  final String? playing;

  final VoidCallback onPlay;
  final VoidCallback onPause;
  final VoidCallback onOpen;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final playing = this.playing;
    final tasks = texts.taskCount(routine.entries.length);
    const inset = EdgeInsets.symmetric(horizontal: TaskRow.overhang);
    return Surface(
      padding: EdgeInsets.only(top: playing == null ? 0 : 12, bottom: 8),
      // Only the one that plays stands out from the page.
      filled: playing != null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (playing != null)
            Padding(
              padding: inset,
              child: Tag(texts.playing, icon: LucideIcons.volume2),
            ),
          SizedBox(
            width: double.infinity,
            child: TaskRow(
              name: routine.name,
              detail: playing == null
                  ? tasks
                  : texts.taskCountAndDuration(tasks, playing),
              onPressed: onOpen,
            ),
          ),
          Padding(
            padding: inset,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                playing == null
                    ? GrowingButton(
                        label: texts.play,
                        spokenLabel: texts.playRoutine(routine.name),
                        icon: LucideIcons.play,
                        onPressed: onPlay,
                      )
                    : GrowingButton(
                        label: texts.pause,
                        spokenLabel: texts.pauseRoutine(routine.name),
                        icon: LucideIcons.pause,
                        onPressed: onPause,
                      ),
                _action(
                  LucideIcons.copy,
                  texts.duplicateRoutine(routine.name),
                  onDuplicate,
                ),
                _action(
                  LucideIcons.trash2,
                  texts.deleteNamed(routine.name),
                  onDelete,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback onPressed) =>
      ShadIconButton.ghost(
        icon: Icon(
          icon,
          size: 20,
          applyTextScaling: true,
          semanticLabel: label,
        ),
        onPressed: onPressed,
      );
}
