import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shadcn_ui/shadcn_ui.dart';

import 'components/setting_builder.dart';
import 'data/database.dart';
import 'data/routine_repository.dart';
import 'data/settings_repository.dart';
import 'data/task_repository.dart';
import 'domain/appearance.dart';
import 'domain/language.dart';
import 'l10n/texts.dart';
import 'screens/home_screen.dart';
import 'theme.dart';

/// The whole app: its theme, its navigation and the data it shows.
class ElPatronApp extends StatefulWidget {
  const ElPatronApp({
    super.key,
    required this.database,
    this.now = DateTime.now,
  });

  final AppDatabase database;
  final DateTime Function() now;

  @override
  State<ElPatronApp> createState() => _ElPatronAppState();
}

class _ElPatronAppState extends State<ElPatronApp> {
  late final _tasks = TaskRepository(widget.database);
  late final _routines = RoutineRepository(widget.database, now: widget.now);
  late final _settings = SettingsRepository(widget.database);

  @override
  Widget build(BuildContext context) => SettingBuilder(
    watch: _settings.watchLanguage,
    loading: const _Opening(),
    builder: (context, language) => SettingBuilder(
      watch: _settings.watchAppearance,
      loading: const _Opening(),
      builder: (context, appearance) => _app(language, appearance),
    ),
  );

  Widget _app(AppLanguage? language, Appearance? appearance) => ShadApp(
    title: 'El Patrón',
    themeMode: switch (appearance) {
      null => ThemeMode.system,
      Appearance.light => ThemeMode.light,
      Appearance.dark => ThemeMode.dark,
    },
    theme: patronTheme(Brightness.light),
    darkTheme: patronTheme(Brightness.dark),
    // Null follows the system.
    locale: language == null ? null : Locale(language.code),
    // The first one is for systems in any other language.
    supportedLocales: [
      for (final language in AppLanguage.values) Locale(language.code),
    ],
    localizationsDelegates: const [AppTexts.delegate],
    home: HomeScreen(
      tasks: _tasks,
      routines: _routines,
      settings: _settings,
      now: widget.now,
    ),
  );
}

/// Only the background, so that no text shows in the wrong language.
class _Opening extends StatelessWidget {
  const _Opening();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: patronTheme(MediaQuery.platformBrightnessOf(context))
        .colorScheme
        .background,
  );
}
