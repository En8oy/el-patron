import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute, Scaffold;
import 'package:shadcn_ui/shadcn_ui.dart';

import '../components/boss.dart';
import '../components/boss_lines.dart';
import '../components/confirm_dialog.dart';
import '../components/growing_button.dart';
import '../components/heading.dart';
import '../components/note.dart';
import '../components/screen_band.dart';
import '../components/side_by_side.dart';
import '../components/supervision_text.dart';
import '../components/surface.dart';
import '../device/app_window.dart';
import '../device/supervision_device.dart';
import '../domain/course.dart';
import '../domain/task.dart';
import '../l10n/texts.dart';
import 'supervision_run.dart';

const _pageWidth = 640.0;

/// Opens the supervision of [task], which has to have one.
///
/// It takes the place of one that is on top, which has to be finished.
void openSupervision(
  BuildContext context,
  Task task, {
  Duration Function()? elapsed,
}) => Navigator.of(context)
  ..popUntil((route) => route is! _SupervisionRoute)
  ..push(
    _SupervisionRoute(
      builder: (_) => SupervisionScreen(task: task, elapsed: elapsed),
    ),
  );

class _SupervisionRoute extends MaterialPageRoute<void> {
  _SupervisionRoute({required super.builder});
}

/// Tells the screens below it whether a supervision is running, so that alerts
/// only notify then. One that finished is not, also with its results open.
class Supervising extends InheritedWidget {
  const Supervising({
    super.key,
    required this.running,
    this.window,
    required super.child,
  });

  final ValueNotifier<bool> running;

  /// The window of the app, where closing it can only hide it. It asks first
  /// while one is running.
  final AppWindow? window;

  static ValueNotifier<bool>? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<Supervising>()?.running;

  static AppWindow? windowOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<Supervising>()?.window;

  @override
  bool updateShouldNotify(Supervising oldWidget) =>
      running != oldWidget.running || window != oldWidget.window;
}

/// Leads the person through the parts and rests of a supervised [task].
class SupervisionScreen extends StatefulWidget {
  const SupervisionScreen({super.key, required this.task, this.elapsed});

  final Task task;

  /// A clock that only goes forward. By default, a [Stopwatch].
  final Duration Function()? elapsed;

  @override
  State<SupervisionScreen> createState() => _SupervisionScreenState();
}

class _SupervisionScreenState extends State<SupervisionScreen>
    with WidgetsBindingObserver {
  SupervisionRun? _run;

  /// Null once this one ended: another one may be running.
  ValueNotifier<bool>? _supervising;

  AppWindow? _window;
  StreamSubscription<void>? _closings;

  /// Whether the question to leave is on the screen.
  var _asking = false;

  /// Whether the person closed the window, which hides if they leave.
  var _hides = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _supervising = Supervising.of(context)?..value = true;
    _window = Supervising.windowOf(context);
    _closings = _window?.closeAsked.listen((_) => _onWindowClosed());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final texts = context.texts;
    final run = _run;
    if (run != null) {
      run.texts = texts;
      return;
    }
    final watch = Stopwatch()..start();
    _run = SupervisionRun(
      widget.task.supervision!,
      device: DeviceScope.of(context),
      elapsed: widget.elapsed ?? () => watch.elapsed,
      texts: texts,
    )..view.addListener(_tellFinished);
  }

  void _tellFinished() {
    if (_run!.view.value.result != null) _tellEnded();
  }

  void _tellEnded() {
    _supervising?.value = false;
    _supervising = null;
  }

  /// Hidden, a supervision that waits would keep every alert from covering the
  /// screen.
  void _onWindowClosed() {
    // One that ended does not stop it: the app hides it.
    if (_supervising == null) return;
    _hides = true;
    if (!_asking) unawaited(_leave());
  }

  void _hideIfClosed() {
    if (_hides) unawaited(_window!.hideWindow());
    _hides = false;
  }

  @override
  void didChangeAppLifecycleState(
    AppLifecycleState state,
  ) => _run?.setOut(switch (defaultTargetPlatform) {
    // A window is only in front with the focus.
    TargetPlatform.linux ||
    TargetPlatform.windows ||
    TargetPlatform.macOS => state != AppLifecycleState.resumed,
    // A phone also takes the focus away for a dialog of the system.
    _ => state == AppLifecycleState.hidden || state == AppLifecycleState.paused,
  });

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_closings?.cancel());
    _run?.dispose();
    _supervising?.value = false;
    super.dispose();
  }

  Future<void> _leave() async {
    final run = _run!;
    if (run.view.value.result == null) {
      run.ask();
      // It ended at that very moment: the result is worth seeing.
      if (run.view.value.result != null) return _hideIfClosed();
      _asking = true;
      final leaves = await _confirmLeaving(run);
      _asking = false;
      if (!mounted) return;
      if (!leaves) {
        _hides = false;
        return run.stay();
      }
      run.close();
      // Not when this page is gone: another one may have started by then.
      _tellEnded();
      _hideIfClosed();
    }
    Navigator.pop(context);
  }

  /// Going on from the notification answers the question too, and closes it.
  Future<bool> _confirmLeaving(SupervisionRun run) async {
    final texts = context.texts;
    final navigator = Navigator.of(context, rootNavigator: true);
    final page = ModalRoute.of(context);
    void closeIfGoesOn() {
      if (!run.view.value.paused) {
        navigator.popUntil((route) => route == page || route.isFirst);
      }
    }

    run.view.addListener(closeIfGoesOn);
    final leaves = await confirm(
      context,
      title: texts.leaveSupervision,
      message: texts.leavingSupervision,
      action: texts.leave,
      cancel: texts.stay,
    );
    run.view.removeListener(closeIfGoesOn);
    return leaves;
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _run!.view,
    builder: (context, view, _) => PopScope(
      canPop: view.result != null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: ShadTheme.of(context).colorScheme.background,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final content = [
              ScreenBand(
                title: widget.task.name,
                status: _run!.stageText(
                  view.stage,
                  view.partIndex,
                  context.texts,
                ),
                maxWidth: _pageWidth,
              ),
              PageColumn(
                maxWidth: _pageWidth,
                padding: const EdgeInsets.all(24),
                child: _stage(context, view),
              ),
            ];
            final actions = PageColumn(
              maxWidth: _pageWidth,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: _actions(context, view),
            );
            final line = PageColumn(
              maxWidth: _pageWidth,
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: _line(context, view),
            );
            // With little height the buttons go right below the time, and what
            // El Patrón says after them.
            final pinned =
                constraints.maxHeight >=
                MediaQuery.textScalerOf(context).scale(480);
            if (!pinned) {
              return SingleChildScrollView(
                child: SafeArea(
                  top: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [...content, actions, line],
                  ),
                ),
              );
            }
            return SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [...content, line],
                      ),
                    ),
                  ),
                  actions,
                ],
              ),
            );
          },
        ),
      ),
    ),
  );

  Widget _stage(BuildContext context, SupervisionView view) {
    final texts = context.texts;
    final run = _run!;
    final result = view.result;
    if (result != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          _Announced(
            about: texts.supervisionFinished,
            text: texts.partsDoneOf(result.partsDone, run.parts.length),
          ),
          _Fact(texts.totalTime, clockText(result.spent)),
          if (result.away > 0) _Fact(texts.outOfTheApp, clockText(result.away)),
        ],
      );
    }
    final inPart = view.stage == Stage.part;
    final what = _Announced(
      about: run.stageText(view.stage, view.partIndex, texts),
      text: inPart
          ? run.parts[view.partIndex].part.textIn(texts)
          : run.nextText(view.stage, view.partIndex, texts),
      isNow: inPart,
    );
    final clock = _Clock(view.seconds, still: view.paused);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: inPart ? [what, clock] : [clock, what],
    );
  }

  Widget _actions(BuildContext context, SupervisionView view) {
    final texts = context.texts;
    final run = _run!;
    Widget first(String label, VoidCallback onPressed) => GrowingButton(
      label: label,
      variant: ShadButtonVariant.primary,
      large: true,
      fills: true,
      onPressed: onPressed,
    );
    if (view.result != null) {
      return first(texts.close, () {
        if (run.takesTouch) _leave();
      });
    }
    final running = view.stage != Stage.ready && !view.paused;
    final pause = GrowingButton(
      label: texts.pauseSupervision,
      fills: true,
      onPressed: run.pauseOrResume,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        if (view.paused)
          first(texts.goOn, run.pauseOrResume)
        else if (running) ...[
          first(
            view.stage == Stage.part ? texts.partDone : texts.skipRest,
            run.next,
          ),
          SideBySide(
            GrowingButton(
              label: texts.addOneMinute,
              fills: true,
              onPressed: run.addMinute,
            ),
            pause,
          ),
        ] else
          pause,
        GrowingButton(
          label: texts.leave,
          variant: ShadButtonVariant.ghost,
          fills: true,
          onPressed: _leave,
        ),
      ],
    );
  }

  Widget _line(BuildContext context, SupervisionView view) {
    final (:mood, :number) = view.line;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Surface(
          padding: const EdgeInsets.all(16),
          child: _BossSays(
            bossLines(mood, context.texts)[number],
            temper: _temper(view),
          ),
        ),
        if (!view.canNotify && view.result == null)
          Note(context.texts.notificationMissing),
      ],
    );
  }
}

/// How El Patrón takes what he says now.
BossTemper _temper(SupervisionView view) => switch (view.line.mood) {
  _ when view.result != null => BossTemper.proud,
  _ when view.paused => BossTemper.suspicious,
  // A supervision never says the line of an alert.
  BossMood.start ||
  BossMood.part ||
  BossMood.rest ||
  BossMood.alert => BossTemper.watching,
  BossMood.hurry => BossTemper.suspicious,
  // It ended a while ago, and nobody has said so.
  BossMood.insist when view.seconds <= -60 => BossTemper.furious,
  BossMood.insist => BossTemper.angry,
  BossMood.end => BossTemper.proud,
};

/// El Patrón and what he says, or him above it before a word breaks.
class _BossSays extends StatelessWidget {
  const _BossSays(this.text, {required this.temper});

  final String text;
  final BossTemper temper;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final boss = Boss(
      temper,
      pose: switch (temper) {
        BossTemper.angry || BossTemper.furious => BossPose.fist,
        BossTemper.proud => BossPose.hat,
        _ => BossPose.hips,
      },
      size: 112,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final beside =
            constraints.maxWidth >=
            128 + MediaQuery.textScalerOf(context).scale(150);
        final line = Text(
          text,
          textAlign: beside ? TextAlign.start : TextAlign.center,
          style: theme.textTheme.large.copyWith(
            color: theme.colorScheme.cardForeground,
          ),
        );
        return beside
            ? Row(
                spacing: 16,
                children: [
                  boss,
                  Expanded(child: line),
                ],
              )
            : Column(spacing: 12, children: [boss, line]);
      },
    );
  }
}

/// What to do now or next. Screen readers announce it when it changes, with
/// what it is [about]: two parts can ask for the same.
class _Announced extends StatelessWidget {
  const _Announced({
    required this.about,
    required this.text,
    this.isNow = true,
  });

  final String about;
  final String text;

  /// What comes next is smaller.
  final bool isNow;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    header: true,
    label: [about, text].join('. '),
    excludeSemantics: true,
    child: DefaultTextStyle.merge(
      textAlign: TextAlign.center,
      child: isNow
          ? Heading(text)
          : Text(
              text,
              style: ShadTheme.of(context).textTheme.large.copyWith(
                color: ShadTheme.of(context).colorScheme.foreground,
              ),
            ),
    ),
  );
}

/// The time that is left, as large as it fits. In extra time it has a plus.
class _Clock extends StatelessWidget {
  const _Clock(this.seconds, {required this.still});

  final int seconds;

  /// Whether it is paused.
  final bool still;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        '${seconds < 0 ? '+' : ''}${clockText(seconds.abs())}',
        // Already large: growing would push the buttons out of sight.
        textScaler: TextScaler.noScaling,
        style: theme.textTheme.h4.copyWith(
          fontSize: 96,
          height: 1.1,
          color: still
              ? theme.colorScheme.mutedForeground
              : theme.colorScheme.foreground,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// A line of the result, such as the total time.
class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return MergeSemantics(
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Text(label, style: theme.textTheme.p),
          Text(
            value,
            style: theme.textTheme.h4.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
