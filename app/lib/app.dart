import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shadcn_ui/shadcn_ui.dart';

import 'data/database.dart';
import 'data/routine_repository.dart';
import 'data/task_repository.dart';
import 'screens/library_screen.dart';
import 'theme.dart';

/// The whole app: its theme, its navigation and the data it shows.
class ElPatronApp extends StatefulWidget {
  const ElPatronApp({super.key, required this.database});

  final AppDatabase database;

  @override
  State<ElPatronApp> createState() => _ElPatronAppState();
}

class _ElPatronAppState extends State<ElPatronApp> {
  late final _tasks = TaskRepository(widget.database);
  late final _routines = RoutineRepository(widget.database);

  @override
  Widget build(BuildContext context) => ShadApp(
    title: 'El Patrón',
    themeMode: ThemeMode.system,
    theme: patronTheme(Brightness.light),
    darkTheme: patronTheme(Brightness.dark),
    home: LibraryScreen(tasks: _tasks, routines: _routines),
  );
}
