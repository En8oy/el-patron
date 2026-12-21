import 'dart:convert';
import 'dart:io';

import 'package:el_patron/domain/id.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The Supabase that runs on this PC. Its keys are asked to it, never written
/// down.
class LocalServer {
  LocalServer._(this._url, this._publicKey, this._admin);

  final String _url;
  final String _publicKey;
  final SupabaseClient _admin;

  /// Finds the server. For `setUpAll`.
  static Future<LocalServer> find() async {
    final result = await Process.run('npx', [
      'supabase@3.7.0',
      'status',
      '-o',
      'json',
    ], workingDirectory: '..');
    final output = result.stdout as String;
    final start = output.indexOf('{');
    if (result.exitCode != 0 || start < 0) {
      throw StateError(
        'The local Supabase is not running. Start it from the root of the '
        'repository: npx supabase@3.7.0 start\n${result.stderr}',
      );
    }
    final status = jsonDecode(output.substring(start)) as Map<String, dynamic>;
    final url = status['API_URL'] as String;
    final admin = _client(url, status['SECRET_KEY'] as String);
    addTearDown(admin.dispose);
    return LocalServer._(url, status['PUBLISHABLE_KEY'] as String, admin);
  }

  /// Creates someone new, who is removed when the test ends.
  Future<Person> newPerson() async {
    final email = '${newId()}@example.com';
    final password = newId();
    final created = await _admin.auth.admin.createUser(
      AdminUserAttributes(email: email, password: password, emailConfirm: true),
    );
    final id = created.user!.id;
    final person = Person._(this, id, email, password);
    addTearDown(person.delete);
    return person;
  }

  /// The plain client: the one of Flutter needs a platform to keep the session.
  static SupabaseClient _client(String url, String key) => SupabaseClient(
    url,
    key,
    authOptions: const AuthClientOptions(
      autoRefreshToken: false,
      authFlowType: AuthFlowType.implicit,
    ),
  );
}

class Person {
  Person._(this._server, this.id, this.email, this.password);

  final LocalServer _server;
  final String id;
  final String email;
  final String password;
  bool _deleted = false;

  /// Removes the account, as if from another device.
  Future<void> delete() async {
    if (_deleted) return;
    _deleted = true;
    await _server._admin.auth.admin.deleteUser(id);
  }

  /// A client of a new device where the person signed in.
  Future<SupabaseClient> signIn() async {
    final client = LocalServer._client(_server._url, _server._publicKey);
    addTearDown(client.dispose);
    await client.auth.signInWithPassword(email: email, password: password);
    return client;
  }
}
