import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../account/account.dart';
import '../data/routine_repository.dart';
import '../domain/routine.dart';
import '../l10n/texts.dart';
import '../sync/sync_runner.dart';
import 'entry_problem.dart';
import 'growing_button.dart';
import 'problem_notice.dart';

/// The notices that every section of the app shows above what it has.
class SectionNotices extends InheritedWidget {
  const SectionNotices({
    super.key,
    required this.notices,
    required super.child,
  });

  final List<Widget> notices;

  /// None outside the sections.
  static List<Widget> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SectionNotices>()?.notices ??
      const [];

  @override
  bool updateShouldNotify(SectionNotices oldWidget) =>
      oldWidget.notices != notices;
}

/// The [notices] above [child], when there are any.
Widget withNotices(List<Widget> notices, Widget child) => notices.isEmpty
    ? child
    : Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 24,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: notices,
          ),
          child,
        ],
      );

/// Gives the sections in [child] the notices about the account: a session that
/// ended, and the entries that a sync left without days or hours.
class AccountNotices extends StatefulWidget {
  const AccountNotices({
    super.key,
    required this.account,
    required this.routines,
    required this.onSignInAgain,
    required this.child,
  });

  final Account account;
  final RoutineRepository routines;
  final VoidCallback onSignInAgain;
  final Widget child;

  @override
  State<AccountNotices> createState() => _AccountNoticesState();
}

class _AccountNoticesState extends State<AccountNotices> {
  StreamSubscription<List<Routine>>? _watching;

  /// Null until the routines are first read.
  List<Routine>? _routines;

  /// Whether the last status that came was [Syncing].
  bool _syncing = false;

  /// The entries without days or hours when the sync began. While the
  /// routines were never read, the first read gives them.
  Set<String>? _before;
  bool _beforeFromFirstRead = false;

  /// The entries that a sync left without days or hours, and still are.
  final _left = <String>{};

  ValueListenable<SyncStatus> get _status => widget.account.sync.status;

  @override
  void initState() {
    super.initState();
    _watch();
    _status.addListener(_onStatus);
    _onStatus();
  }

  @override
  void dispose() {
    _status.removeListener(_onStatus);
    unawaited(_watching?.cancel());
    super.dispose();
  }

  /// Watches the routines. With [countFrom], the first list, which is read
  /// after what came before, counts the entries left without days or hours
  /// that were not in it. Only subscriptions read the database, and they end
  /// with the widget.
  void _watch({Set<String>? countFrom}) {
    unawaited(_watching?.cancel());
    var first = true;
    _watching = widget.routines.watchAll().listen(
      (routines) => setState(() {
        final without = _withoutWhen(routines);
        if (first && countFrom != null) {
          _left.addAll(without.difference(countFrom));
        }
        if (_beforeFromFirstRead) {
          _before = without;
          _beforeFromFirstRead = false;
        }
        first = false;
        _routines = routines;
        _left.retainAll(without);
      }),
      // The sections say it themselves.
      onError: (Object _) {},
    );
  }

  void _onStatus() {
    final syncing = _status.value is Syncing;
    if (syncing == _syncing) return;
    _syncing = syncing;
    if (syncing) {
      if (_routines case final routines?) {
        _before = _withoutWhen(routines);
      } else {
        _beforeFromFirstRead = true;
      }
      return;
    }
    _beforeFromFirstRead = false;
    if (_before case final before?) {
      _before = null;
      // What the sync wrote is stored before it says it ended, so a new read
      // has it, even when the routines did not change.
      _watch(countFrom: before);
    }
  }

  static Set<String> _withoutWhen(List<Routine> routines) => {
    for (final routine in routines)
      for (final entry in routine.entries)
        if (routine.needsWhen(entry)) entry.id,
  };

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.account.state,
    builder: (context, state, _) => SectionNotices(
      notices: [
        if (state is SessionExpired) _expired(context),
        ?_leftWithoutWhen(context),
      ],
      child: widget.child,
    ),
  );

  Widget _expired(BuildContext context) {
    final texts = context.texts;
    if (!widget.account.hasServer) return ProblemNotice(texts.syncOff);
    return ProblemNotice(
      texts.sessionEnded,
      actions: [
        GrowingButton(
          label: texts.signInAgainToSync,
          icon: LucideIcons.logIn,
          variant: ShadButtonVariant.primary,
          onPressed: widget.onSignInAgain,
        ),
      ],
    );
  }

  Widget? _leftWithoutWhen(BuildContext context) {
    final routines = _routines ?? const [];
    final names = [
      for (final routine in routines)
        if (routine.entries.any((e) => _left.contains(e.id))) routine.name,
    ];
    final count = [
      for (final routine in routines)
        for (final entry in routine.entries)
          if (_left.contains(entry.id)) entry,
    ].length;
    if (count == 0) return null;
    final texts = context.texts;
    return ProblemNotice(
      texts.leftWithoutWhen(count, listed(names, texts)),
      actions: [
        GrowingButton(
          label: texts.gotIt,
          onPressed: () => setState(_left.clear),
        ),
      ],
    );
  }
}
