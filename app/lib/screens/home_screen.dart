import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../account/account.dart';
import '../alerts/alert_device.dart';
import '../alerts/alert_options.dart';
import '../alerts/alert_runner.dart';
import '../alerts/android_alerts.dart';
import '../components/alerts_section.dart';
import '../components/screen_band.dart';
import '../components/section_notices.dart';
import '../components/text_growth.dart';
import '../data/routine_repository.dart';
import '../data/settings_repository.dart';
import '../data/task_repository.dart';
import '../domain/task.dart';
import '../l10n/texts.dart';
import '../theme.dart';
import '../theme/style_details.dart';
import 'library_screen.dart';
import 'routines_screen.dart';
import 'settings_screen.dart';
import 'sign_in_screen.dart';
import 'supervision_screen.dart';
import 'today_screen.dart';

enum _Section {
  today(LucideIcons.sun),
  routines(LucideIcons.calendarDays),
  library(LucideIcons.libraryBig),
  settings(LucideIcons.settings);

  const _Section(this.icon);

  final IconData icon;

  String label(AppTexts texts) => switch (this) {
    today => texts.today,
    routines => texts.routines,
    library => texts.library,
    settings => texts.settings,
  };
}

/// The sections of the app and the bar to move between them. Each one stays as
/// it was left.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.account,
    required this.tasks,
    required this.routines,
    required this.settings,
    required this.now,
    required this.emailCodes,
    this.alerts,
    this.androidAlerts,
    this.alertOptions = const AlertOptions(),
  });

  final Account account;
  final TaskRepository tasks;
  final RoutineRepository routines;
  final SettingsRepository settings;
  final DateTime Function() now;

  /// Whether signing in again offers to recover the password with a code.
  final bool emailCodes;

  /// Where this app shows alerts while it is open; null where it does not.
  final AlertDevice? alerts;

  /// Android, which shows them by itself; null in the others.
  final AndroidAlerts? androidAlerts;

  /// What Settings offers about them.
  final AlertOptions alertOptions;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _library = GlobalKey<LibraryScreenState>();
  final _routines = GlobalKey<RoutinesScreenState>();
  final _settings = GlobalKey<SettingsScreenState>();
  var _current = _Section.today;

  // At most one of them, null where there are no alerts. They end with this
  // screen, so that none sounds after signing out.
  AlertRunner? _alerts;
  AlertPlanner? _planner;

  ValueNotifier<bool>? _supervising;
  StreamSubscription<String>? _touched;

  @override
  void initState() {
    super.initState();
    _supervising = Supervising.of(context);
    if (widget.alerts case final device?) _startRunner(device);
    if (widget.androidAlerts case final alerts?) {
      _planner = AlertPlanner(
        routines: widget.routines,
        settings: widget.settings,
        alerts: alerts,
        now: widget.now,
      );
      _planner!.opened.listen((entry) => _start(entry?.task));
      _planner!.start();
    }
  }

  void _startRunner(AlertDevice device) {
    final runner = _alerts = AlertRunner(
      routines: widget.routines,
      settings: widget.settings,
      device: device,
      now: widget.now,
    );
    runner.started.listen((alert) => _start(alert.entry.task));
    _supervising?.addListener(_tellSupervising);
    try {
      _touched = device.opened.listen(
        (_) => unawaited(_openToday()),
        onError: (Object _) {},
      );
    } catch (_) {
      // Alerts go on without it.
    }
    runner.start();
  }

  @override
  void dispose() {
    _supervising?.removeListener(_tellSupervising);
    unawaited(_touched?.cancel());
    unawaited(_alerts?.stop());
    unawaited(_planner?.stop());
    super.dispose();
  }

  void _tellSupervising() => _alerts!.supervising = _supervising!.value;

  /// The runner knows it before the screen of the supervision is there.
  bool get _isSupervising =>
      _alerts?.supervising ?? _supervising?.value ?? false;

  /// Opens the supervision of [task], or Today when it has none.
  void _start(Task? task) {
    if (task?.supervision == null) {
      unawaited(_openToday());
      return;
    }
    // The one that runs is left alone.
    if (_isSupervising) return;
    // Before the next alert is shown: the screen is not there yet.
    _alerts?.supervising = true;
    openSupervision(context, task!);
    // After it, so that the window does not show what was there before.
    unawaited(_openApp());
  }

  Future<void> _openApp() async {
    try {
      await widget.alerts?.openApp();
    } catch (_) {
      // The supervision waits for the person to open it.
    }
  }

  /// Closes what is over the sections, as far as each page lets it, and goes to
  /// Today. A supervision that runs is left alone.
  Future<void> _openToday() async {
    if (_isSupervising) return;
    final navigator = Navigator.of(context);
    while (true) {
      late Route<Object?> top;
      // Only looks at the one on top.
      navigator.popUntil((route) {
        top = route;
        return true;
      });
      if (top.isFirst) break;
      await navigator.maybePop();
      // It stays, maybe to ask first.
      if (!mounted || top.isActive) return;
    }
    await _goTo(_Section.today);
  }

  Future<void> _goTo(_Section section) async {
    if (section == _current) return;
    final mayLeave = switch (_current) {
      _Section.today => true,
      // A choice saves itself, also from another section, but signing out
      // keeps the person here until it ends.
      _Section.settings => !_settings.currentState!.isWriting,
      _Section.routines => !_routines.currentState!.isBusy,
      _Section.library => await _library.currentState!.closeForm(),
    };
    if (mayLeave && mounted) setState(() => _current = section);
  }

  void _signInAgain() => openSignInAgain(
    context,
    widget.account,
    widget.now,
    emailCodes: widget.emailCodes,
  );

  void _back() {
    // The form beside the library closes itself first.
    if (_current == _Section.library && _library.currentState!.hasOpenForm) {
      return;
    }
    _goTo(_Section.today);
  }

  bool get _hasAlerts => widget.alerts != null || widget.androidAlerts != null;

  /// Today, which also says that alerts are off or can fail.
  Widget _today() {
    final today = TodayScreen(
      tasks: widget.tasks,
      routines: widget.routines,
      now: widget.now,
      onChooseRoutine: () => _goTo(_Section.routines),
    );
    if (!_hasAlerts) return today;
    return AlertsNotices(
      settings: widget.settings,
      permissions: widget.alertOptions.permissions,
      cannotNotify: widget.alertOptions.cannotNotify,
      onOpenSettings: () => _goTo(_Section.settings),
      child: today,
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.widthOf(context) >= wideWindow;
    return PopScope(
      canPop: _current == _Section.today,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: ShadTheme.of(context).colorScheme.background,
        bottomNavigationBar: wide ? null : _BottomBar(_current, _goTo),
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide) _SideBar(_current, _goTo),
            // The key keeps the sections when the bar changes its place.
            Expanded(
              key: const ValueKey('sections'),
              child: MediaQuery.removePadding(
                context: context,
                removeLeft: wide,
                // All the sections are built: they cannot share one.
                child: PrimaryScrollController.none(
                  child: AccountNotices(
                    account: widget.account,
                    routines: widget.routines,
                    onSignInAgain: _signInAgain,
                    child: IndexedStack(
                      sizing: StackFit.expand,
                      index: _current.index,
                      children: [
                        _today(),
                        RoutinesScreen(
                          key: _routines,
                          tasks: widget.tasks,
                          routines: widget.routines,
                          now: widget.now,
                        ),
                        LibraryScreen(
                          key: _library,
                          tasks: widget.tasks,
                          routines: widget.routines,
                        ),
                        SettingsScreen(
                          key: _settings,
                          settings: widget.settings,
                          account: widget.account,
                          now: widget.now,
                          onSignInAgain: _signInAgain,
                          alerts: _hasAlerts ? widget.alertOptions : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar(this.current, this.onChosen);

  final _Section current;
  final ValueChanged<_Section> onChosen;

  @override
  Widget build(BuildContext context) {
    final colors = ShadTheme.of(context).colorScheme;
    final details = StyleScope.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        border: Border(
          top: BorderSide(color: colors.border, width: details.outline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) => MediaQuery.withClampedTextScaling(
            // The names side by side, with 2 free on each side.
            maxScaleFactor: growthIn(
              constraints.maxWidth / _Section.values.length - 4,
              longest: details.longestSection,
              limit: 1.4,
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(
                children: [
                  for (final section in _Section.values)
                    Expanded(
                      child: _BarItem(
                        section,
                        selected: section == current,
                        onPressed: () => onChosen(section),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SideBar extends StatelessWidget {
  const _SideBar(this.current, this.onChosen);

  final _Section current;
  final ValueChanged<_Section> onChosen;

  @override
  Widget build(BuildContext context) => Container(
    width: 240,
    decoration: BoxDecoration(
      border: Border(
        right: BorderSide(
          color: ShadTheme.of(context).colorScheme.border,
          width: StyleScope.of(context).outline,
        ),
      ),
    ),
    child: SafeArea(
      right: false,
      // Its width never changes, and more would break the names.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.8,
        child: SingleChildScrollView(
          primary: false,
          padding: const EdgeInsets.fromLTRB(12, 24, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              for (final section in _Section.values)
                _BarItem(
                  section,
                  selected: section == current,
                  beside: true,
                  onPressed: () => onChosen(section),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A section in the bar. The current one has a colored spot behind its icon and
/// a heavier name.
class _BarItem extends StatelessWidget {
  _BarItem(
    this.section, {
    required this.selected,
    this.beside = false,
    required this.onPressed,
  }) : super(key: ValueKey('go to ${section.name}'));

  final _Section section;
  final bool selected;

  /// Puts the name beside the icon instead of below.
  final bool beside;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final colors = theme.colorScheme;
    final children = [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
        decoration: ShapeDecoration(
          shape: StyleScope.of(context).tag,
          color: selected ? colors.barSpot : null,
        ),
        child: Icon(
          section.icon,
          size: 20,
          applyTextScaling: true,
          color: selected ? colors.barSpotForeground : colors.mutedForeground,
        ),
      ),
      Flexible(
        fit: beside ? FlexFit.tight : FlexFit.loose,
        child: Text(
          section.label(context.texts),
          textAlign: beside ? TextAlign.start : TextAlign.center,
          style: (selected ? theme.textTheme.h4 : theme.textTheme.small)
              .copyWith(
                fontSize: theme.textTheme.small.fontSize,
                color: selected ? colors.foreground : colors.mutedForeground,
              ),
        ),
      ),
    ];
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: ShadButton.ghost(
            // Zero lets the item grow with its text.
            height: 0,
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
            onPressed: onPressed,
            child: Expanded(
              child: beside
                  ? Row(spacing: 12, children: children)
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 2,
                      children: children,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
