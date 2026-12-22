import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shadcn_ui/shadcn_ui.dart';

import 'account/account.dart';
import 'config.dart';
import 'components/setting_builder.dart';
import 'data/database.dart';
import 'data/routine_repository.dart';
import 'data/settings_repository.dart';
import 'data/task_repository.dart';
import 'domain/appearance.dart';
import 'domain/language.dart';
import 'l10n/texts.dart';
import 'screens/home_screen.dart';
import 'screens/opening_failed_screen.dart';
import 'screens/sign_in_screen.dart';
import 'theme.dart';

/// The whole app: its theme, its navigation and the data it shows, which needs
/// an account.
class ElPatronApp extends StatefulWidget {
  const ElPatronApp({
    super.key,
    required this.database,
    required this.account,
    this.now = DateTime.now,
    this.emailCodes = emailCodesEnabled,
  });

  final AppDatabase database;

  /// Opened here.
  final Account account;

  final DateTime Function() now;

  /// Whether accounts can be created and passwords recovered with email codes.
  final bool emailCodes;

  @override
  State<ElPatronApp> createState() => _ElPatronAppState();
}

enum _Opening { running, failed, done }

class _ElPatronAppState extends State<ElPatronApp> {
  late final _tasks = TaskRepository(widget.database);
  late final _routines = RoutineRepository(widget.database, now: widget.now);
  late final _settings = SettingsRepository(widget.database);
  var _opening = _Opening.running;

  @override
  void initState() {
    super.initState();
    unawaited(_openAccount());
  }

  Future<void> _openAccount() async {
    var opening = _Opening.done;
    try {
      await widget.account.open();
    } catch (error, stack) {
      logAccountFailure(error, stack);
      opening = _Opening.failed;
    }
    if (mounted) setState(() => _opening = opening);
  }

  void _tryAgain() {
    setState(() => _opening = _Opening.running);
    unawaited(_openAccount());
  }

  @override
  Widget build(BuildContext context) => SettingBuilder(
    watch: _settings.watchLanguage,
    loading: const _Background(),
    builder: (context, language) => SettingBuilder(
      watch: _settings.watchAppearance,
      loading: const _Background(),
      builder: (context, appearance) => ValueListenableBuilder(
        valueListenable: widget.account.state,
        builder: (context, account, _) => _opening == _Opening.running
            ? const _Background()
            : _app(language, appearance, account),
      ),
    ),
  );

  Widget _app(
    AppLanguage? language,
    Appearance? appearance,
    AccountState account,
  ) => ShadApp(
    // Another app when the person comes or goes, so that no page or dialog of
    // the one before stays open.
    key: ValueKey((_opening, account is SignedOut)),
    title: appName,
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
    home: switch ((_opening, account)) {
      (_Opening.failed, _) => OpeningFailedScreen(onTryAgain: _tryAgain),
      (_, SignedOut()) => SignInScreen(
        auth: widget.account.auth,
        now: widget.now,
        emailCodes: widget.emailCodes,
      ),
      // Without a session the data is still theirs.
      (_, SignedIn() || SessionExpired()) => HomeScreen(
        account: widget.account,
        tasks: _tasks,
        routines: _routines,
        settings: _settings,
        now: widget.now,
        emailCodes: widget.emailCodes,
      ),
    },
  );
}

/// Only the background, so that no text shows in the wrong language.
class _Background extends StatelessWidget {
  const _Background();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: patronTheme(MediaQuery.platformBrightnessOf(context))
        .colorScheme
        .background,
  );
}
