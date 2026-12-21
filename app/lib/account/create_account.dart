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

/// Joins the parts of the account of this app, over [database]. Once, when the
/// app starts. Needs no internet, and neither does the [Account.open] that has
/// to follow.
Future<Account> createAccount(AppDatabase database) async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = SharedPreferencesLocalStorage(persistSessionKey: 'session');
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseKey,
    authOptions: FlutterAuthClientOptions(
      localStorage: storage,
      // Only GoogleSignIn takes what the browser brings back.
      detectSessionInUri: false,
    ),
  );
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
