import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../alerts/alert_content.dart';
import '../alerts/alert_options.dart';
import '../data/settings_repository.dart';
import '../domain/look.dart';
import '../l10n/texts.dart';
import '../screens/supervision_screen.dart' show Supervising;
import 'choice_picker.dart';
import 'growing_button.dart';
import 'heading.dart';
import 'note.dart';
import 'problem_notice.dart';
import 'section_notices.dart';
import 'setting_builder.dart';
import 'single_write.dart';

/// Reads again what nobody tells about: each time this appears, and when the
/// app comes back to the front with it in view.
mixin _ReadsWhenShown<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  var _inView = false;

  void read();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The sections out of view are built too.
    final inView = Visibility.of(context);
    if (inView && !_inView) read();
    _inView = inView;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _inView) read();
  }
}

/// The permissions that are missing, or null when they cannot be read.
Future<List<AlertPermission>?> _missingIn(AlertPermissions? permissions) async {
  try {
    return await permissions?.missing();
  } catch (_) {
    return null;
  }
}

/// The part of Settings about the alerts of this device.
class AlertsSection extends StatefulWidget {
  const AlertsSection({
    super.key,
    required this.settings,
    required this.options,
    required this.now,
  });

  final SettingsRepository settings;
  final AlertOptions options;
  final DateTime Function() now;

  @override
  State<AlertsSection> createState() => AlertsSectionState();
}

/// [isBusy] while it saves a choice.
class AlertsSectionState extends State<AlertsSection>
    with WidgetsBindingObserver, SingleWrite, _ReadsWhenShown {
  /// Null until it is read.
  bool? _startsWithSession;

  var _missing = <AlertPermission>[];

  late final StreamSubscription<Look> _looks;

  /// The one of the start until it is read, or when it cannot be.
  var _look = const Look();

  /// Runs while a trial is coming.
  Timer? _trialWaits;

  ValueNotifier<bool>? _supervising;

  /// From pressing until the trial ends.
  var _trying = false;

  /// How the last trial went wrong.
  var _alreadyShowing = false;
  var _notShown = false;
  var _silent = false;

  @override
  void initState() {
    super.initState();
    _looks = widget.settings.watchLook().listen(
      (look) => _look = look,
      onError: (Object _) {},
    );
    _supervising = Supervising.of(context)?..addListener(_onSupervising);
  }

  @override
  void dispose() {
    _supervising?.removeListener(_onSupervising);
    unawaited(_looks.cancel());
    _trialWaits?.cancel();
    super.dispose();
  }

  @override
  void read() {
    unawaited(_readAutostart());
    unawaited(_readPermissions());
  }

  Future<void> _readAutostart() async {
    try {
      final on = await widget.options.autostart?.isOn;
      if (mounted) setState(() => _startsWithSession = on);
    } catch (_) {
      // What was read before stays.
    }
  }

  Future<void> _readPermissions() async {
    final missing = await _missingIn(widget.options.permissions);
    if (missing != null && mounted) setState(() => _missing = missing);
  }

  Future<void> _turnAlerts(bool on) => write(
    context.texts.alertsNotSaved,
    () => widget.settings.setAlertsOn(on),
  );

  Future<void> _startWithSession(bool on) async {
    final autostart = widget.options.autostart!;
    await write(
      context.texts.autostartNotSaved,
      () => on ? autostart.turnOn() : autostart.turnOff(),
    );
    await _readAutostart();
  }

  Future<void> _fix(AlertPermission permission) => write(
    context.texts.permissionNotOpened,
    () => widget.options.permissions!.open(permission),
  );

  void _try() {
    // The button is off only once it is drawn again.
    if (_trying) return;
    setState(() {
      _trying = true;
      _alreadyShowing = false;
      _notShown = false;
      _silent = false;
    });
    if (widget.options.systemWaits) {
      unawaited(_showTrial());
    } else {
      _trialWaits = Timer(trialWait, () => unawaited(_showTrial()));
    }
  }

  /// Takes back a trial that waits here: it would cover the supervision. A
  /// system that waits by itself only notifies during one.
  void _onSupervising() {
    if (!_supervising!.value || widget.options.systemWaits) return;
    if (!(_trialWaits?.isActive ?? false)) return;
    _trialWaits!.cancel();
    _trying = false;
    // The supervision says it while it is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _showTrial() async {
    final systemWaits = widget.options.systemWaits;
    var sounded = true;
    var alreadyShowing = false;
    var notShown = false;
    var coming = false;
    try {
      final now = widget.now();
      final content = trialContent(
        texts: context.texts,
        // When it appears.
        now: systemWaits ? now.add(trialWait) : now,
        look: _look,
        brightness: ShadTheme.of(context).brightness,
      );
      sounded = await widget.options.trial!(content);
      coming = systemWaits;
    } on StateError {
      alreadyShowing = true;
    } catch (_) {
      notShown = true;
    } finally {
      if (mounted) {
        if (coming) {
          _trialWaits = Timer(trialWait, () => setState(() => _trying = false));
        }
        setState(() {
          _trying = coming;
          _alreadyShowing = alreadyShowing;
          _notShown = notShown;
          _silent = !sounded;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final theme = ShadTheme.of(context);
    final options = widget.options;
    final quit = options.quit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Heading(texts.alerts),
        SettingBuilder(
          watch: widget.settings.watchAlertsOn,
          loading: const SizedBox.shrink(),
          // Null when it cannot be read.
          builder: (context, on) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              ChoicePicker<bool?>(
                key: const ValueKey('alerts on'),
                label: texts.alertsOnThisDevice,
                choices: [
                  Choice(true, texts.alertsOn),
                  Choice(false, texts.alertsOff),
                ],
                value: on,
                onChanged: (on) => _turnAlerts(on!),
              ),
              if ((on ?? false) && quit != null)
                Text(
                  texts.appGoesOn,
                  style: theme.textTheme.p.copyWith(
                    color: theme.colorScheme.mutedForeground,
                  ),
                ),
              if (options.cannotNotify case final cannotNotify?
                  when on ?? false)
                ValueListenableBuilder(
                  valueListenable: cannotNotify,
                  builder: (context, cannot, _) => cannot
                      ? ProblemNotice(texts.alertsCannotNotify)
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
        if (options.trial != null)
          GrowingButton(
            label: _trying ? texts.tryAlertComing : texts.tryAlert,
            icon: LucideIcons.bellRing,
            onPressed: _trying ? null : _try,
          ),
        if (_alreadyShowing) Note(texts.alertAlreadyShowing),
        if (_notShown) ProblemNotice(texts.trialNotShown),
        if (_silent) ProblemNotice(texts.trialSilent),
        if (options.permissions != null) ...[
          for (final permission in _missing) _lacking(texts, permission),
          // No app can check them.
          Note(texts.xiaomiSteps),
        ],
        if (options.autostart != null)
          ChoicePicker<bool?>(
            key: const ValueKey('autostart'),
            label: texts.startWithSession,
            choices: [Choice(true, texts.yes), Choice(false, texts.no)],
            value: _startsWithSession,
            onChanged: (on) => _startWithSession(on!),
          ),
        if (quit != null)
          GrowingButton(
            label: texts.quitApp,
            icon: LucideIcons.power,
            onPressed: quit,
          ),
      ],
    );
  }

  Widget _lacking(AppTexts texts, AlertPermission permission) {
    final problem = switch (permission) {
      AlertPermission.notifications => texts.permissionNotifications,
      AlertPermission.fullScreen => texts.permissionFullScreen,
      AlertPermission.overlay => texts.permissionOverlay,
      AlertPermission.battery => texts.permissionBattery,
      AlertPermission.exactAlarms => texts.permissionExactAlarms,
    };
    return ProblemNotice(
      problem,
      actions: [
        GrowingButton(
          label: texts.fixPermission,
          spokenLabel: '${texts.fixPermission}. $problem',
          onPressed: () => _fix(permission),
        ),
      ],
    );
  }
}

/// Adds to the notices of [child] one that says that alerts are off, or that
/// they can fail.
class AlertsNotices extends StatefulWidget {
  const AlertsNotices({
    super.key,
    required this.settings,
    required this.permissions,
    this.cannotNotify,
    required this.onOpenSettings,
    required this.child,
  });

  final SettingsRepository settings;
  final AlertPermissions? permissions;

  /// See [AlertOptions.cannotNotify].
  final ValueListenable<bool>? cannotNotify;
  final VoidCallback onOpenSettings;
  final Widget child;

  @override
  State<AlertsNotices> createState() => _AlertsNoticesState();
}

class _AlertsNoticesState extends State<AlertsNotices>
    with WidgetsBindingObserver, _ReadsWhenShown {
  late final StreamSubscription<bool> _changes;

  /// Whether the choice was read, or failed to be: nothing is said before.
  var _read = false;

  /// Null while it cannot be read.
  bool? _on;

  var _missing = <AlertPermission>[];

  @override
  void initState() {
    super.initState();
    _changes = widget.settings.watchAlertsOn().listen(
      (on) => setState(() {
        _read = true;
        _on = on;
      }),
      // Settings shows that it cannot be read.
      onError: (Object _) => setState(() => _read = true),
    );
    widget.cannotNotify?.addListener(_onCannotNotify);
  }

  void _onCannotNotify() => setState(() {});

  @override
  void dispose() {
    widget.cannotNotify?.removeListener(_onCannotNotify);
    unawaited(_changes.cancel());
    super.dispose();
  }

  @override
  void read() => unawaited(_readPermissions());

  Future<void> _readPermissions() async {
    final missing = await _missingIn(widget.permissions);
    if (missing != null && mounted) setState(() => _missing = missing);
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final problems = [
      if (_read && _on == false)
        texts.alertsAreOff
      else if (_read) ...[
        if (_missing.isNotEmpty) texts.alertsCanFail,
        if (widget.cannotNotify?.value ?? false) texts.alertsCannotNotify,
      ],
    ];
    return SectionNotices(
      notices: [
        ...SectionNotices.of(context),
        for (final problem in problems)
          ProblemNotice(
            problem,
            actions: [
              GrowingButton(
                label: texts.openSettings,
                icon: LucideIcons.settings,
                onPressed: widget.onOpenSettings,
              ),
            ],
          ),
      ],
      child: widget.child,
    );
  }
}
