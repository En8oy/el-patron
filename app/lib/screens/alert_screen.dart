import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../alerts/alert_content.dart';
import '../alerts/alert_device.dart';
import '../components/boss.dart';
import '../components/growing_button.dart';
import '../components/heading.dart';
import '../components/screen_band.dart';
import '../components/side_by_side.dart';
import '../components/surface.dart';
import '../domain/schedule.dart';
import '../l10n/texts.dart';
import '../theme.dart';
import '../theme/style_details.dart';

const _pageWidth = 640.0;

/// How long it waits for an answer, so that nobody is ever locked out.
const _patience = Duration(minutes: 10);

/// The alert that covers the screen, in the language and look of its [content].
///
/// It only needs an app around it, so that any system can show it.
class AlertScreen extends StatefulWidget {
  const AlertScreen({super.key, required this.content, required this.onAnswer});

  final AlertContent content;

  /// Called once.
  final void Function(AlertAnswer answer) onAnswer;

  @override
  State<AlertScreen> createState() => _AlertScreenState();
}

class _AlertScreenState extends State<AlertScreen> {
  late final Timer _timer;
  var _answered = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(_patience, () => _answer(AlertAnswer.timeout));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  void _answer(AlertAnswer answer) {
    if (_answered) return;
    _answered = true;
    _timer.cancel();
    widget.onAnswer(answer);
  }

  @override
  Widget build(BuildContext context) {
    final content = widget.content;
    return StyleScope(
      details: detailsOf(content.look.style),
      child: ShadTheme(
        data: patronTheme(
          content.brightness ?? ShadTheme.of(context).brightness,
          content.look,
        ),
        child: Localizations.override(
          context: context,
          locale: Locale(content.language.code),
          delegates: const [AppTexts.delegate],
          child: PopScope(canPop: false, child: Builder(builder: _page)),
        ),
      ),
    );
  }

  Widget _page(BuildContext context) {
    final theme = ShadTheme.of(context);
    final content = widget.content;
    final time = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        '${ClockTime(content.at.hour, content.at.minute)}',
        // Already large: growing would push the buttons out of sight.
        textScaler: TextScaler.noScaling,
        style: theme.textTheme.h4.copyWith(
          fontSize: 96,
          height: 1.1,
          color: theme.colorScheme.foreground,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    final what = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        DefaultTextStyle.merge(
          textAlign: TextAlign.center,
          child: Heading(content.title),
        ),
        if (content.aim case final aim?)
          Text(
            aim,
            textAlign: TextAlign.center,
            style: theme.textTheme.large.copyWith(
              color: theme.colorScheme.foreground,
            ),
          ),
      ],
    );
    final said = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        const Center(
          child: Boss(BossTemper.watching, pose: BossPose.hips, size: 144),
        ),
        Surface(
          padding: const EdgeInsets.all(16),
          child: Text(
            content.message,
            textAlign: TextAlign.center,
            style: theme.textTheme.large.copyWith(
              color: theme.colorScheme.cardForeground,
            ),
          ),
        ),
      ],
    );

    Widget column(List<Widget> children) => PageColumn(
      maxWidth: _pageWidth,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: children,
      ),
    );

    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // With little height the buttons go right below the name.
            final pinned =
                constraints.maxHeight >=
                MediaQuery.textScalerOf(context).scale(480);
            if (!pinned) {
              return SingleChildScrollView(
                child: column([time, what, _actions(context), said]),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: column([time, what, said]),
                    ),
                  ),
                ),
                PageColumn(
                  maxWidth: _pageWidth,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  child: _actions(context),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _actions(BuildContext context) {
    final texts = context.texts;
    final skip = GrowingButton(
      label: texts.alertSkip,
      fills: true,
      onPressed: () => _answer(AlertAnswer.skip),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        GrowingButton(
          label: texts.alertStart,
          variant: ShadButtonVariant.primary,
          large: true,
          fills: true,
          autofocus: true,
          onPressed: () => _answer(AlertAnswer.start),
        ),
        if (widget.content.canSnooze)
          SideBySide(
            GrowingButton(
              label: texts.alertSnooze,
              fills: true,
              onPressed: () => _answer(AlertAnswer.snooze),
            ),
            skip,
          )
        else
          skip,
      ],
    );
  }
}
