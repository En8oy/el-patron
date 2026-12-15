import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute, Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/column_wrap.dart';
import '../components/confirm_dialog.dart';
import '../components/empty_state.dart';
import '../components/name_dialog.dart';
import '../components/problem_notice.dart';
import '../components/screen_band.dart';
import '../components/single_write.dart';
import '../components/task_row.dart';
import '../data/routine_repository.dart';
import '../data/task_repository.dart';
import '../domain/id.dart';
import '../domain/routine.dart';
import 'routine_screen.dart';

/// Every weekly plan of the person, to create, open, copy and delete them.
class RoutinesScreen extends StatefulWidget {
  const RoutinesScreen({
    super.key,
    required this.tasks,
    required this.routines,
  });

  final TaskRepository tasks;
  final RoutineRepository routines;

  @override
  State<RoutinesScreen> createState() => _RoutinesScreenState();
}

class _RoutinesScreenState extends State<RoutinesScreen> with SingleWrite {
  late final _routines = widget.routines.watchAll();

  void _open(String id) {
    if (isBusy || !mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RoutineScreen(
          tasks: widget.tasks,
          routines: widget.routines,
          routineId: id,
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

  Future<void> _delete(Routine routine) =>
      write('The routine was not deleted', () async {
        final confirmed = await confirm(
          context,
          title: 'Delete ${routine.name}?',
          message: 'The plan will be gone. Its tasks stay in your library.',
          action: 'Delete',
          cancel: 'Keep it',
        );
        if (confirmed) await widget.routines.delete(routine.id);
      });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ShadTheme.of(context).colorScheme.background,
    body: StreamBuilder(
      stream: _routines,
      builder: (context, snapshot) {
        final routines = snapshot.data;
        if (snapshot.hasError) {
          return _page(
            const ProblemNotice(
              'Your routines could not be opened. Close the app and open it '
              'again.',
            ),
          );
        }
        if (routines == null) {
          return _page(
            Text(
              'Opening your routines',
              style: ShadTheme.of(context).textTheme.p,
            ),
          );
        }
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
            runGap: 8,
            children: [
              for (final routine in routines)
                _RoutineRow(
                  key: ValueKey(routine.id),
                  routine: routine,
                  onOpen: () => _open(routine.id),
                  onDuplicate: () => _duplicate(routine),
                  onDelete: () => _delete(routine),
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
    onBack: Navigator.canPop(context) ? () => Navigator.pop(context) : null,
    actions: actions,
    overhang: overhang,
    child: child,
  );
}

class _RoutineRow extends StatelessWidget {
  const _RoutineRow({
    super.key,
    required this.routine,
    required this.onOpen,
    required this.onDuplicate,
    required this.onDelete,
  });

  final Routine routine;
  final VoidCallback onOpen;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final row = TaskRow(
      name: routine.name,
      detail: switch (routine.entries.length) {
        0 => 'No tasks yet',
        1 => '1 task',
        final count => '$count tasks',
      },
      onPressed: onOpen,
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        _action(
          context,
          LucideIcons.copy,
          'Duplicate ${routine.name}',
          onDuplicate,
        ),
        _action(
          context,
          LucideIcons.trash2,
          'Delete ${routine.name}',
          onDelete,
        ),
      ],
    );
    final scaler = MediaQuery.textScalerOf(context);
    if (MediaQuery.widthOf(context) < scaler.scale(300)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row,
          Padding(
            // The buttons are wider than their icons, which line up with the
            // name.
            padding: const EdgeInsetsDirectional.only(start: 8),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: actions,
            ),
          ),
        ],
      );
    }
    return Row(
      spacing: 8,
      children: [
        Expanded(child: row),
        actions,
      ],
    );
  }

  Widget _action(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onPressed,
  ) => ShadIconButton.ghost(
    icon: Icon(icon, size: 20, applyTextScaling: true, semanticLabel: label),
    onPressed: onPressed,
  );
}
