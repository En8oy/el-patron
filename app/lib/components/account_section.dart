import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../account/account.dart';
import '../l10n/texts.dart';
import '../sync/sync_runner.dart';
import 'confirm_dialog.dart';
import 'growing_button.dart';
import 'growing_input.dart';
import 'heading.dart';
import 'single_write.dart';

/// What a person reads about the state of the sync, while signed in.
String syncStatusText(SyncStatus status, DateTime now, AppTexts t) =>
    switch (status) {
      Synced(at: null) => t.notSyncedYet,
      Synced(:final at?) => _syncedAgo(now.difference(at), t),
      Syncing() => t.syncing,
      WaitingForInternet(:final pending) => t.waitingForInternet(pending),
      SignInAgain() => t.signInAgainToSync,
      UpdateApp() => t.updateAppToSync,
      SyncFailed() => t.syncFailed,
    };

String _syncedAgo(Duration ago, AppTexts t) {
  if (ago.inMinutes < 1) return t.syncedJustNow;
  if (ago.inHours < 1) return t.syncedMinutesAgo(ago.inMinutes);
  if (ago.inDays < 1) return t.syncedHoursAgo(ago.inHours);
  return t.syncedDaysAgo(ago.inDays);
}

/// The part of Settings about the account: whose the data is, how its sync
/// goes, and the ways to leave.
class AccountSection extends StatefulWidget {
  const AccountSection({
    super.key,
    required this.account,
    required this.now,
    required this.onSignInAgain,
  });

  final Account account;
  final DateTime Function() now;

  /// Opens signing in again, after the session ended.
  final VoidCallback onSignInAgain;

  @override
  State<AccountSection> createState() => AccountSectionState();
}

/// [isBusy] while it signs out or deletes, from the first question on.
class AccountSectionState extends State<AccountSection> with SingleWrite {
  /// Moves the time of the last sync on.
  late final Timer _clock;

  /// Whether what is left is being sent before signing out.
  bool _emptying = false;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  Account get _account => widget.account;

  Future<void> _signOut() => write(context.texts.notSignedOut, () async {
    setState(() => _emptying = true);
    int left;
    try {
      left = await _account.tryToEmpty();
    } finally {
      if (mounted) setState(() => _emptying = false);
    }
    while (true) {
      if (!mounted) return;
      final texts = context.texts;
      final confirmed = await confirm(
        context,
        title: texts.signOutQuestion,
        message: [
          if (left > 0) texts.changesWouldBeLost(left),
          texts.signingOut,
        ].join(' '),
        action: texts.signOut,
        cancel: texts.staySignedIn,
      );
      if (!confirmed) return;
      try {
        // Only what the person agreed to lose.
        return await _account.signOut(expectedPending: left);
      } on ChangesLeft catch (more) {
        left = more.count;
      }
    }
  });

  Future<void> _delete(String email) =>
      write(context.texts.accountNotDeleted, () async {
        final texts = context.texts;
        final confirmed = await showAppDialog<bool>(
          context,
          title: texts.deleteAccountQuestion,
          message: '${texts.deletingAccount} ${texts.removeGoogleAccess}',
          cancel: texts.keepIt,
          builder: (_) => _DeleteFields(email: email),
        );
        if (confirmed != true) return;
        await _account.deleteAccount();
      });

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _account.state,
    builder: (context, state, _) => ValueListenableBuilder(
      valueListenable: _account.sync.status,
      builder: (context, status, _) => switch (state) {
        SignedOut() => const SizedBox.shrink(),
        SignedIn(:final person) => _section(
          context,
          email: person.email,
          status: _status(context, status),
          canDelete: true,
        ),
        SessionExpired(:final email) => _section(
          context,
          email: email,
          status: _expired(context),
          canDelete: false,
        ),
      },
    ),
  );

  Widget _section(
    BuildContext context, {
    required String email,
    required Widget status,
    required bool canDelete,
  }) {
    final theme = ShadTheme.of(context);
    final texts = context.texts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Heading(texts.account),
        Text(
          // A long one breaks after the @ rather than anywhere.
          email.replaceFirst('@', '@\u200B'),
          semanticsLabel: email,
          style: theme.textTheme.large.copyWith(
            color: theme.colorScheme.foreground,
          ),
        ),
        status,
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            GrowingButton(
              label: _emptying ? texts.oneMoment : texts.signOut,
              icon: LucideIcons.logOut,
              onPressed: isBusy ? null : _signOut,
            ),
            if (canDelete)
              GrowingButton(
                label: texts.deleteAccount,
                icon: LucideIcons.trash2,
                color: theme.colorScheme.destructive,
                onPressed: isBusy ? null : () => _delete(email),
              ),
          ],
        ),
      ],
    );
  }

  /// The state of the sync, and what can be done about it.
  Widget _status(BuildContext context, SyncStatus status) {
    final theme = ShadTheme.of(context);
    final texts = context.texts;
    final text = syncStatusText(status, widget.now(), texts);
    final action = switch (status) {
      Synced() || WaitingForInternet() => texts.syncNow,
      SyncFailed() => texts.tryAgain,
      Syncing() || SignInAgain() || UpdateApp() => null,
    };
    // Plain text, without the room that a notice takes: "sincronización"
    // has to fit a narrow phone with large text.
    final shown = Text(
      text,
      style: switch (status) {
        UpdateApp() || SyncFailed() => theme.textTheme.large.copyWith(
          color: theme.colorScheme.destructive,
        ),
        _ => theme.textTheme.p.copyWith(
          color: theme.colorScheme.mutedForeground,
        ),
      },
    );
    if (action == null) return shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        shown,
        GrowingButton(
          label: action,
          icon: LucideIcons.refreshCw,
          onPressed: () => unawaited(_account.sync.syncNow()),
        ),
      ],
    );
  }

  Widget _expired(BuildContext context) {
    final texts = context.texts;
    if (!_account.hasServer) {
      final theme = ShadTheme.of(context);
      return Text(
        texts.syncOff,
        style: theme.textTheme.p.copyWith(
          color: theme.colorScheme.mutedForeground,
        ),
      );
    }
    return GrowingButton(
      label: texts.signInAgainToSync,
      icon: LucideIcons.logIn,
      variant: ShadButtonVariant.primary,
      onPressed: widget.onSignInAgain,
    );
  }
}

/// Asks to type [email], and only then lets the account be deleted.
class _DeleteFields extends StatefulWidget {
  const _DeleteFields({required this.email});

  final String email;

  @override
  State<_DeleteFields> createState() => _DeleteFieldsState();
}

class _DeleteFieldsState extends State<_DeleteFields> {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  /// As the server compares emails: without spaces around, and in any case.
  bool get _matches =>
      _typed.text.trim().toLowerCase() == widget.email.trim().toLowerCase();

  void _confirm() {
    if (_matches) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final texts = context.texts;
    final label = texts.typeEmailToDelete(widget.email);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        ExcludeSemantics(
          child: Text(
            texts.typeEmailToDelete(widget.email.replaceFirst('@', '@\u200B')),
            style: theme.textTheme.small.copyWith(
              color: theme.colorScheme.foreground,
            ),
          ),
        ),
        GrowingInput(
          name: label,
          controller: _typed,
          keyboard: TextInputType.emailAddress,
          isProse: false,
          onSubmitted: _confirm,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            GrowingButton(
              label: texts.keepIt,
              onPressed: () => Navigator.pop(context, false),
            ),
            GrowingButton(
              label: texts.delete,
              variant: ShadButtonVariant.destructive,
              onPressed: _matches ? _confirm : null,
            ),
          ],
        ),
      ],
    );
  }
}
