import 'package:el_patron/account/account.dart';
import 'package:el_patron/app.dart';
import 'package:el_patron/data/database.dart';
import 'package:flutter/foundation.dart';

/// Someone signed in already, without a server or a sync.
class _SignedInAccount implements Account {
  @override
  final state = ValueNotifier<AccountState>(
    const SignedIn(Person(id: 'ana', email: 'ana@example.com')),
  );

  @override
  Future<void> open() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The app on [database] as someone signed in sees it.
ElPatronApp signedInApp(
  AppDatabase database, {
  DateTime Function() now = DateTime.now,
}) => ElPatronApp(database: database, account: _SignedInAccount(), now: now);
