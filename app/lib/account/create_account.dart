import 'dart:developer';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/database.dart';
import '../data/repair.dart';
import '../data/settings_repository.dart';
import '../data/sync_store.dart';
import '../l10n/app_texts.dart';
import '../sync/supabase_sync_api.dart';
import '../sync/sync_runner.dart';
import 'account.dart';
import 'google_return.dart';
import 'supabase_auth_api.dart';
import 'unavailable_api.dart';

/// Joins the parts of the account of this app, over [database]. Once, when the
/// app starts. Needs no internet, and neither does the [Account.open] that has
/// to follow.
///
/// When Supabase cannot start, the data of this device still opens, without
/// sync until the next opening.
///
/// [startSupabase] is for tests.
Future<Account> createAccount(
  AppDatabase database, {
  @visibleForTesting Future<void> Function(LocalStorage storage)? startSupabase,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final start = startSupabase ?? _startSupabase;
  var storage = _newStorage();
  if (!await _tryToStart(start, storage)) {
    // Supabase only fails when the stored session cannot be read at all, and
    // it would not be at any later opening either. The data and its owner
    // stay: the same person signs in again.
    try {
      await storage.removePersistedSession();
    } catch (_) {
      // The storage itself cannot be read.
    }
    storage = _newStorage();
    if (!await _tryToStart(start, storage)) {
      final store = UnavailableSyncStore(database);
      return Account(
        const UnavailableAuthApi(),
        store,
        SyncRunner(store, const UnavailableSyncApi()),
        hasServer: false,
      );
    }
  }
  final client = Supabase.instance.client;
  final store = SyncStore(database);
  final google = GoogleSignIn(
    () => defaultTargetPlatform == TargetPlatform.android
        ? LinkDoor(AppLinks().uriLinkStream)
        : LoopbackDoor(() => _textsOf(database)),
    (page) => launchUrl(page, mode: LaunchMode.externalApplication),
  );
  return Account(
    SupabaseAuthApi(
      client,
      storage,
      google,
      newSession: (verifiers) => GoTrueClient(
        url: '$supabaseUrl/auth/v1',
        headers: const {'apikey': supabaseKey},
        autoRefreshToken: false,
        asyncStorage: verifiers,
      ),
    ),
    store,
    SyncRunner(
      store,
      SupabaseSyncApi(client, owner: store.owner),
      repair: Repair(database).run,
    ),
  );
}

/// Each one can be initialized only once.
SharedPreferencesLocalStorage _newStorage() =>
    SharedPreferencesLocalStorage(persistSessionKey: 'session');

Future<void> _startSupabase(LocalStorage storage) => Supabase.initialize(
  url: supabaseUrl,
  publishableKey: supabaseKey,
  authOptions: FlutterAuthClientOptions(
    localStorage: storage,
    // Only GoogleSignIn takes what the browser brings back.
    detectSessionInUri: false,
  ),
);

/// Whether Supabase started. When it did not, it can be started again.
Future<bool> _tryToStart(
  Future<void> Function(LocalStorage storage) start,
  LocalStorage storage,
) async {
  try {
    await start(storage);
    return true;
  } catch (error, stack) {
    log(
      'Supabase did not start',
      name: 'account',
      // Not what it says: it may quote the stored session.
      error: error.runtimeType,
      stackTrace: stack,
    );
    try {
      // It counts as started even after failing.
      await Supabase.instance.dispose();
    } catch (_) {
      // It never got that far.
    }
    return false;
  }
}

/// The texts in the language of the app, for what is shown outside of it.
Future<AppTexts> _textsOf(AppDatabase database) async {
  final chosen = await SettingsRepository(database).watchLanguage().first;
  return lookupAppTexts(
    chosen == null
        ? basicLocaleListResolution(
            PlatformDispatcher.instance.locales,
            AppTexts.supportedLocales,
          )
        : Locale(chosen.code),
  );
}
