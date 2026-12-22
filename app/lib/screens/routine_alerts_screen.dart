import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/alert_picker.dart';
import '../components/edit_form.dart';
import '../components/problem_notice.dart';
import '../components/screen_band.dart';
import '../components/single_write.dart';
import '../data/routine_repository.dart';
import '../data/task_repository.dart';
import '../domain/names.dart';
import '../domain/routine.dart';
import '../domain/task.dart';
import '../l10n/texts.dart';

/// How each task of one routine alerts, to change several at once. Each choice
/// is saved as it is made, and belongs to the task.
class RoutineAlertsScreen extends StatefulWidget {
  const RoutineAlertsScreen({
    super.key,
    required this.tasks,
    required this.routines,
    required this.routineId,
  });

  final TaskRepository tasks;
  final RoutineRepository routines;
  final String routineId;

  @override
  State<RoutineAlertsScreen> createState() => _RoutineAlertsScreenState();
}

class _RoutineAlertsScreenState extends State<RoutineAlertsScreen>
    with SingleWrite {
  late final _routine = widget.routines.watch(widget.routineId);

  Future<void> _choose(Task task, AlertStyle alert) => write(
    context.texts.taskNotSaved,
    () => widget.tasks.update(
      task.id,
      (latest) => latest!.copyWith(alert: alert),
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    // A write that fails has to be able to say so.
    canPop: !isBusy,
    child: Scaffold(
      backgroundColor: ShadTheme.of(context).colorScheme.background,
      body: StreamBuilder(
        stream: _routine,
        builder: (context, snapshot) => BandPage(
          title: context.texts.alerts,
          subtitle: snapshot.data?.name,
          // Unlike pop, it obeys the PopScope.
          onBack: () => Navigator.maybePop(context),
          child: _content(context, snapshot),
        ),
      ),
    ),
  );

  Widget _content(BuildContext context, AsyncSnapshot<Routine?> snapshot) {
    final texts = context.texts;
    if (snapshot.hasError) return ProblemNotice(texts.routineNotOpened);
    final routine = snapshot.data;
    if (routine == null) {
      return Text(
        snapshot.connectionState == ConnectionState.waiting
            ? texts.openingRoutine
            : texts.routineDeleted,
        style: ShadTheme.of(context).textTheme.p,
      );
    }
    final tasks = sortedByName(
      {for (final entry in routine.entries) entry.task.id: entry.task}.values,
      name: (task) => task.name,
      id: (task) => task.id,
    );
    return NarrowFields(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 24,
        children: [
          for (final task in tasks)
            AlertPicker(
              key: ValueKey(task.id),
              label: task.name,
              value: task.alertStyle,
              onChanged: (alert) => _choose(task, alert),
            ),
        ],
      ),
    );
  }
}
