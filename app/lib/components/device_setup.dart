import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../alerts/alert_options.dart';
import '../l10n/texts.dart';
import 'choice_picker.dart';
import 'growing_button.dart';
import 'note.dart';
import 'reads_when_shown.dart';
import 'single_write.dart';
import 'surface.dart';

/// Prepares this device for the alerts, before there is an account: the
/// permissions that are missing, each with its reason, and starting with the
/// session. Nothing here has to be done to go on.
class DeviceSetup extends StatefulWidget {
  const DeviceSetup({super.key, required this.options});

  /// Whether this system has anything to prepare.
  static bool isNeeded(AlertOptions options) =>
      options.permissions != null || options.autostart != null;

  final AlertOptions options;

  @override
  State<DeviceSetup> createState() => _DeviceSetupState();
}

class _DeviceSetupState extends State<DeviceSetup>
    with WidgetsBindingObserver, SingleWrite, ReadsWhenShown {
  /// Every permission that was missing since this appeared, also once given.
  final _asked = <AlertPermission>{};

  /// Null until they are read.
  List<AlertPermission>? _missing;

  /// Whether the last try to read them failed.
  var _unread = false;

  /// Null until it is read.
  bool? _startsWithSession;

  @override
  void read() {
    if (widget.options.permissions case final permissions?) {
      unawaited(_readPermissions(permissions));
    }
    if (widget.options.autostart != null) unawaited(_readAutostart());
  }

  Future<void> _readPermissions(AlertPermissions permissions) async {
    List<AlertPermission>? missing;
    try {
      missing = await permissions.missing();
    } catch (_) {
      // What was read before stays.
    }
    if (!mounted) return;
    setState(() {
      _unread = missing == null;
      if (missing == null) return;
      _missing = missing;
      _asked.addAll(missing);
    });
  }

  Future<void> _readAutostart() async {
    try {
      final on = await widget.options.autostart!.isOn;
      if (mounted) setState(() => _startsWithSession = on);
    } catch (_) {
      // What was read before stays.
    }
  }

  Future<void> _allow(AlertPermission permission) => write(
    context.texts.permissionNotOpened,
    () => widget.options.permissions!.open(permission),
  );

  Future<void> _startWithSession(bool on) async {
    final autostart = widget.options.autostart!;
    await write(
      context.texts.autostartNotSaved,
      () => on ? autostart.turnOn() : autostart.turnOff(),
    );
    await _readAutostart();
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (widget.options.permissions != null) ...[
          for (final permission in AlertPermission.values)
            if (_asked.contains(permission))
              _Permission(
                permission,
                given: !_missing!.contains(permission),
                onAllow: () => _allow(permission),
              ),
          if (_unread)
            Note(texts.permissionsNotRead)
          else if (_missing != null && _asked.isEmpty)
            Note(texts.nothingToAllow),
          // No app can check them.
          Note(texts.xiaomiSteps),
        ],
        if (widget.options.autostart != null) ...[
          Text(
            texts.whyStartWithSession,
            style: ShadTheme.of(context).textTheme.p
                .copyWith(color: ShadTheme.of(context).colorScheme.foreground),
          ),
          ChoicePicker<bool?>(
            label: texts.startWithSession,
            choices: [Choice(true, texts.yes), Choice(false, texts.no)],
            value: _startsWithSession,
            onChanged: (on) => _startWithSession(on!),
          ),
        ],
      ],
    );
  }
}

/// A permission, why El Patrón needs it, and the way to give it.
class _Permission extends StatelessWidget {
  const _Permission(
    this.permission, {
    required this.given,
    required this.onAllow,
  });

  final AlertPermission permission;
  final bool given;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final texts = context.texts;
    final ink = theme.colorScheme.cardForeground;
    final (name, why) = switch (permission) {
      AlertPermission.notifications => (
        texts.allowNotifications,
        texts.whyNotifications,
      ),
      AlertPermission.fullScreen => (
        texts.allowFullScreen,
        texts.whyFullScreen,
      ),
      AlertPermission.overlay => (texts.allowOverlay, texts.whyOverlay),
      AlertPermission.battery => (texts.allowBattery, texts.whyBattery),
      AlertPermission.exactAlarms => (
        texts.allowExactAlarms,
        texts.whyExactAlarms,
      ),
    };
    return Surface(
      padding: const EdgeInsets.all(16),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: theme.textTheme.h4.copyWith(color: ink)),
              Text(why, style: theme.textTheme.p.copyWith(color: ink)),
            ],
          ),
          if (given)
            // As high as the button it takes the place of.
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Icon(
                    LucideIcons.check,
                    size: 20,
                    applyTextScaling: true,
                    color: ink,
                  ),
                  Text(
                    texts.allowed,
                    style: theme.textTheme.small.copyWith(color: ink),
                  ),
                ],
              ),
            )
          else
            GrowingButton(
              label: texts.allow,
              spokenLabel: '${texts.allow}. $name',
              variant: ShadButtonVariant.primary,
              onPressed: onAllow,
            ),
        ],
      ),
    );
  }
}
