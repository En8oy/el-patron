import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute, Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/column_wrap.dart';
import '../components/confirm_dialog.dart';
import '../components/empty_state.dart';
import '../components/name_dialog.dart';
import '../components/playing_builder.dart';
import '../components/playing_text.dart';
import '../components/problem_notice.dart';
import '../components/growing_button.dart';
import '../components/screen_band.dart';
import '../components/single_write.dart';
import '../components/tag.dart';
import '../components/task_row.dart';
import '../data/routine_repository.dart';
import '../data/task_repository.dart';
import '../domain/activation.dart';
import '../domain/id.dart';
import '../domain/playing.dart';
import '../domain/routine.dart';
import '../l10n/texts.dart';
import 'play_actions.dart';
import 'routine_screen.dart';

/// Every weekly plan of the person, to create, open, copy and delete them.
class RoutinesScreen extends StatefulWidget {
  const RoutinesScreen({
    super.key,
    required this.tasks,
    required this.routines,
    required this.now,
  });

  final TaskRepository tasks;
  final RoutineRepository routines;
  final DateTime Function() now;

  @override
  State<RoutinesScreen> createState() => RoutinesScreenState();
}

class RoutinesScreenState extends State<RoutinesScreen>
    with SingleWrite, PlayActions {
  @override
  RoutineRepository get routines => widget.routines;

  @override
  DateTime Function() get now => widget.now;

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
    final id = await write('The routine was not created', () async {
      final name = await askName(
        context,
        title: 'Name your routine',
        action: 'Create',
      );
      if (name == null) return null;
      final routine = Routine(id: newId(), name: name, entries: const []);
      await widget.routines.save(routine);
      return routine.id;
    });
    if (id != null) _open(id);
  }

  Future<void> _duplicate(Routine routine) async {
    final id = await write('The routine was not duplicated', () async {
      final name = await askName(
        context,
        title: 'Name the copy',
        initial: '${routine.name} copy',
        action: 'Duplicate',
      );
      if (name == null) return null;
      return widget.routines.duplicate(routine.id, name: name);
    });
    if (id != null) _open(id);
  }

  Future<void> _delete(Routine routine, PlayingNow data) =>
      write('The routine was not deleted', () async {
        final now = widget.now();
        final plays = activeAt(data.history, now)?.routineId == routine.id;
        final next = returnAfter(data.history, [
          for (final other in data.routines)
            if (other.id != routine.id) other,
        ], now);
        final confirmed = await confirm(
          context,
          title: 'Delete ${routine.name}?',
          message: [
            if (plays)
              deletingPlayingText(routine, next, now: now, t: context.texts),
            'The plan will be gone. Its tasks stay in your library.',
          ].join('\n\n'),
          action: 'Delete',
          cancel: 'Keep it',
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
          return _page(
            const ProblemNotice(
              'Your routines could not be opened. Close the app and open it '
              'again.',
            ),
          );
        }
        if (data == null) {
          return _page(
            Text(
              'Opening your routines',
              style: ShadTheme.of(context).textTheme.p,
            ),
          );
        }
        final (:now, :routines, history: _, :playing) = data;
        if (routines.isEmpty) {
          return _page(
            EmptyState(
              title: 'The boss wants a plan',
              message:
                  'A routine is a plan for your whole week, made of tasks and '
                  'when to do them. Make one for work, another for vacation.',
              action: 'Create a routine',
              onAction: _create,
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
            (label: 'New routine', icon: LucideIcons.plus, onPressed: _create),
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
    title: 'Routines',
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
    final theme = ShadTheme.of(context);
    final playing = this.playing;
    const inset = EdgeInsets.symmetric(horizontal: TaskRow.overhang);
    return Container(
      padding: EdgeInsets.only(top: playing == null ? 0 : 12, bottom: 8),
      decoration: BoxDecoration(
        color: playing == null ? null : theme.colorScheme.card,
        borderRadius: theme.radius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (playing != null)
            const Padding(
              padding: inset,
              child: Tag('Playing', icon: LucideIcons.volume2),
            ),
          SizedBox(
            width: double.infinity,
            child: TaskRow(
              name: routine.name,
              detail: [
                switch (routine.entries.length) {
                  0 => 'No tasks yet',
                  1 => '1 task',
                  final count => '$count tasks',
                },
                ?playing,
              ].join('. '),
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
                        label: 'Play',
                        spokenLabel: 'Play ${routine.name}',
                        icon: LucideIcons.play,
                        onPressed: onPlay,
                      )
                    : GrowingButton(
                        label: 'Pause',
                        spokenLabel: 'Pause ${routine.name}',
                        icon: LucideIcons.pause,
                        onPressed: onPause,
                      ),
                _action(
                  LucideIcons.copy,
                  'Duplicate ${routine.name}',
                  onDuplicate,
                ),
                _action(LucideIcons.trash2, 'Delete ${routine.name}', onDelete),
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
