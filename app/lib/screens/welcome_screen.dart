import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../account/account.dart';
import '../alerts/alert_options.dart';
import '../components/boss.dart';
import '../components/boss_page.dart';
import '../components/device_setup.dart';
import '../components/growing_button.dart';
import '../components/step_progress.dart';
import '../data/settings_repository.dart';
import '../l10n/texts.dart';
import '../theme.dart';
import 'sign_in_screen.dart';

enum _Step { boss, work, device, account }

/// What someone without a session sees. The first time on a device El Patrón
/// introduces himself, in steps that end in the account. After that, only the
/// account.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({
    super.key,
    required this.settings,
    required this.options,
    required this.auth,
    required this.now,
    required this.emailCodes,
  });

  final SettingsRepository settings;

  /// What this system needs or offers for the alerts.
  final AlertOptions options;

  final AuthApi auth;
  final DateTime Function() now;

  /// See [SignInScreen.emailCodes].
  final bool emailCodes;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  /// Null until it is read.
  bool? _introduces;

  late final _alerts = DeviceSetup.isNeeded(widget.options);
  late final _steps = [
    for (final step in _Step.values)
      if (step != _Step.device || _alerts) step,
  ];

  var _step = _Step.boss;

  /// Where the account was opened from, to go back there.
  var _beforeAccount = _Step.boss;

  Progress get _progress =>
      (step: _steps.indexOf(_step) + 1, count: _steps.length);

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    var seen = true;
    try {
      seen = await widget.settings.onboardingSeen();
    } catch (_) {
      // Better none than one each time.
    }
    if (mounted) setState(() => _introduces = !seen);
  }

  void _goTo(_Step step) {
    if (step == _Step.account) {
      _beforeAccount = _step;
      // If it is not saved, it is shown once more.
      widget.settings.setOnboardingSeen().ignore();
    }
    setState(() => _step = step);
  }

  void _next() => _goTo(_steps[_steps.indexOf(_step) + 1]);

  void _back() => setState(
    () => _step = _step == _Step.account
        ? _beforeAccount
        : _steps[_steps.indexOf(_step) - 1],
  );

  @override
  Widget build(BuildContext context) {
    final introduces = _introduces;
    if (introduces == null) {
      return ColoredBox(color: ShadTheme.of(context).colorScheme.background);
    }
    if (!introduces || _step == _Step.account) {
      return SignInScreen(
        auth: widget.auth,
        now: widget.now,
        emailCodes: widget.emailCodes,
        progress: introduces ? _progress : null,
        onBack: introduces ? _back : null,
      );
    }
    final texts = context.texts;
    final (temper, pose, title) = switch (_step) {
      _Step.boss => (BossTemper.proud, BossPose.hips, texts.welcomeTitle),
      _Step.work => (
        BossTemper.watching,
        BossPose.fist,
        texts.welcomeWorkTitle,
      ),
      _ => (BossTemper.suspicious, BossPose.hat, texts.welcomeDeviceTitle),
    };
    final isFirst = _step == _steps.first;
    return PopScope(
      canPop: isFirst,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: BossPage(
        // Each step begins at its top.
        scrollKey: ValueKey(_step),
        progress: _progress,
        temper: temper,
        pose: pose,
        title: title,
        subtitle: _step == _Step.boss ? texts.welcomeWhy : null,
        onSkip: () => _goTo(_Step.account),
        footer: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            // Keeps the other one at the end.
            if (isFirst)
              const SizedBox.shrink()
            else
              GrowingButton(
                label: texts.back,
                icon: LucideIcons.arrowLeft,
                large: true,
                onPressed: _back,
              ),
            GrowingButton(
              label: texts.next,
              variant: ShadButtonVariant.primary,
              large: true,
              onPressed: _next,
            ),
          ],
        ),
        children: [
          if (_step == _Step.work) ...[
            _Line(LucideIcons.listChecks, texts.welcomeRoutine),
            _alerts
                ? _Line(LucideIcons.bellRing, texts.welcomeAlerts)
                : _Line(LucideIcons.calendarDays, texts.welcomePlan),
            _Line(LucideIcons.eye, texts.welcomeSupervision),
          ],
          if (_step == _Step.device) DeviceSetup(options: widget.options),
        ],
      ),
    );
  }
}

/// One of the things that the app does.
class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Icon(
          icon,
          size: 24,
          applyTextScaling: true,
          color: theme.colorScheme.primaryText,
        ),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.p.copyWith(
              color: theme.colorScheme.foreground,
            ),
          ),
        ),
      ],
    );
  }
}
