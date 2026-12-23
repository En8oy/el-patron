import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shadcn_ui/shadcn_ui.dart';

import 'account/account.dart';
import 'alerts/alert_device.dart';
import 'alerts/alert_options.dart';
import 'alerts/android_alerts.dart';
import 'config.dart';
import 'components/screen_band.dart';
import 'components/setting_builder.dart';
import 'data/database.dart';
import 'data/routine_repository.dart';
import 'data/settings_repository.dart';
import 'data/task_repository.dart';
import 'device/app_window.dart';
import 'domain/appearance.dart';
import 'domain/language.dart';
import 'domain/look.dart';
import 'l10n/texts.dart';
import 'screens/home_screen.dart';
import 'screens/opening_failed_screen.dart';
import 'screens/welcome_screen.dart';
import 'screens/supervision_screen.dart' show Supervising;
import 'theme.dart';
import 'theme/palette.dart';
import 'theme/style_details.dart';

/// The whole app: its theme, its navigation and the data it shows, which needs
/// an account.
class ElPatronApp extends StatefulWidget {
  const ElPatronApp({
    super.key,
    required this.database,
    required this.account,
    this.now = DateTime.now,
    this.emailCodes = emailCodesEnabled,
    this.alerts,
    this.androidAlerts,
    this.window,
    this.alertOptions = const AlertOptions(),
  });

  final AppDatabase database;

  /// Opened here.
  final Account account;

  final DateTime Function() now;

  /// Whether accounts can be created and passwords recovered with email codes.
  final bool emailCodes;

  /// Where this app shows alerts while it is open; null where it does not.
  final AlertDevice? alerts;

  /// Android, which shows them by itself; null in the others.
  final AndroidAlerts? androidAlerts;

  /// Null where closing the window ends the app.
  final AppWindow? window;

  /// What Settings offers about them.
  final AlertOptions alertOptions;

  @override
  State<ElPatronApp> createState() => _ElPatronAppState();
}

enum _Opening { running, failed, done }

class _ElPatronAppState extends State<ElPatronApp> {
  late final _tasks = TaskRepository(widget.database);
  late final _routines = RoutineRepository(widget.database, now: widget.now);
  late final _settings = SettingsRepository(widget.database);
  var _opening = _Opening.running;

  /// Whether a supervision is running.
  final _supervising = ValueNotifier(false);

  StreamSubscription<void>? _closings;

  /// Whether the first frame still waits for the look.
  var _holdsFirstFrame = true;

  @override
  void initState() {
    super.initState();
    // What the system shows while an app starts stays until the look is known:
    // no ground of this app is right before that.
    WidgetsBinding.instance.deferFirstFrame();
    if (widget.window case final window?) {
      _supervising.addListener(
        () => unawaited(window.askOnClose(_supervising.value)),
      );
      _closings = window.closeAsked.listen((_) {
        // It ended as the window was closed. Otherwise its screen asks.
        if (!_supervising.value) unawaited(window.hideWindow());
      });
    }
    unawaited(_openAccount());
  }

  @override
  void dispose() {
    _showFirstFrame();
    unawaited(_closings?.cancel());
    _supervising.dispose();
    super.dispose();
  }

  void _showFirstFrame() {
    if (!_holdsFirstFrame) return;
    _holdsFirstFrame = false;
    WidgetsBinding.instance.allowFirstFrame();
  }

  Future<void> _openAccount() async {
    var opening = _Opening.done;
    try {
      await widget.account.open();
    } catch (error, stack) {
      logAccountFailure(error, stack);
      opening = _Opening.failed;
      // It may have started without it, and nothing else would tell.
      unawaited(widget.window?.showWindow());
    }
    if (opening == _Opening.done && widget.account.state.value is SignedOut) {
      // A sign-out that was cut short may have left some.
      widget.androidAlerts?.clearAll().ignore();
    } else if (opening == _Opening.done) {
      // Whoever has an account here knows the app, also after signing out.
      _settings.setOnboardingSeen().ignore();
    }
    if (mounted) setState(() => _opening = opening);
  }

  void _tryAgain() {
    setState(() => _opening = _Opening.running);
    unawaited(_openAccount());
  }

  // The look first, so that the ground has it while the rest is read. The
  // ground shown until then is built but not drawn.
  @override
  Widget build(BuildContext context) => SettingBuilder(
    watch: _settings.watchLook,
    loading: const _Background(),
    builder: (context, chosen) {
      _showFirstFrame();
      // Null when it cannot be read.
      final look = chosen ?? const Look();
      final background = _Background(look);
      return SettingBuilder(
        watch: _settings.watchLanguage,
        loading: background,
        builder: (context, language) => SettingBuilder(
          watch: _settings.watchAppearance,
          loading: background,
          builder: (context, appearance) => ValueListenableBuilder(
            valueListenable: widget.account.state,
            builder: (context, account, _) => _opening == _Opening.running
                ? background
                : StyleScope(
                    details: detailsOf(look.style),
                    child: Supervising(
                      running: _supervising,
                      window: widget.window,
                      child: _app(look, language, appearance, account),
                    ),
                  ),
          ),
        ),
      );
    },
  );

  Widget _app(
    Look look,
    AppLanguage? language,
    Appearance? appearance,
    AccountState account,
  ) => ShadApp(
    // Another app when the person comes or goes, so that no page or dialog of
    // the one before stays open. The look does not change it: pages stay.
    key: ValueKey((_opening, account is SignedOut)),
    title: appName,
    themeMode: switch (appearance) {
      null => ThemeMode.system,
      Appearance.light => ThemeMode.light,
      Appearance.dark => ThemeMode.dark,
    },
    theme: patronTheme(Brightness.light, look),
    darkTheme: patronTheme(Brightness.dark, look),
    // Null follows the system.
    locale: language == null ? null : Locale(language.code),
    // The first one is for systems in any other language.
    supportedLocales: [
      for (final language in AppLanguage.values) Locale(language.code),
    ],
    localizationsDelegates: const [AppTexts.delegate],
    // Where no band is behind the status bar, its icons suit the ground.
    builder: (context, child) => StatusBarIcons(
      over: ShadTheme.of(context).colorScheme.background,
      child: child!,
    ),
    home: switch ((_opening, account)) {
      (_Opening.failed, _) => OpeningFailedScreen(onTryAgain: _tryAgain),
      (_, SignedOut()) => WelcomeScreen(
        settings: _settings,
        options: widget.alertOptions,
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
        alerts: widget.alerts,
        androidAlerts: widget.androidAlerts,
        alertOptions: widget.alertOptions,
      ),
    },
  );
}

/// Only the background, so that no text shows in the wrong language.
class _Background extends StatelessWidget {
  const _Background([this.look = const Look()]);

  final Look look;

  @override
  Widget build(BuildContext context) {
    final color = colorsOf(
      look,
      MediaQuery.platformBrightnessOf(context),
    ).background;
    return StatusBarIcons(
      over: color,
      child: ColoredBox(color: color),
    );
  }
}
