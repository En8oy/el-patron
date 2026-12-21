import 'dart:convert';
import 'dart:io';

import 'package:el_patron/domain/id.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show get;
import 'package:supabase_flutter/supabase_flutter.dart';

/// The Supabase that runs on this PC. Its keys are asked to it, never written
/// down.
class LocalServer {
  LocalServer._(this._url, this._publicKey, this._mail, this._admin);

  final String _url;
  final String _publicKey;

  /// Where the emails that it sends end.
  final String _mail;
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
    return LocalServer._(
      url,
      status['PUBLISHABLE_KEY'] as String,
      status['MAILPIT_URL'] as String,
      admin,
    );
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

  /// A client as the one of the app, where nobody signed in. [email] is of who
  /// will: their account is removed when the test ends.
  SupabaseClient newDevice(String email) {
    final client = SupabaseClient(
      _url,
      _publicKey,
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: _Verifiers(),
      ),
    );
    addTearDown(() async {
      await client.dispose();
      if (await _find(email) case final user?) {
        await _admin.auth.admin.deleteUser(user.id);
      }
    });
    return client;
  }

  Future<bool> hasAccount(String email) async => await _find(email) != null;

  Future<User?> _find(String email) async {
    final users = await _admin.auth.admin.listUsers(perPage: 1000);
    return users.where((user) => user.email == email).firstOrNull;
  }

  /// The emails that reached [email], the last one first.
  Future<List<({String subject, String body})>> emailsTo(String email) async {
    final found = await _getMail(
      'search?query=${Uri.encodeComponent('to:"$email"')}',
    );
    return [
      for (final message in found['messages'] as List)
        await _getMail('message/${(message as Map)['ID']}').then(
          (email) => (
            subject: email['Subject'] as String,
            body: email['HTML'] as String,
          ),
        ),
    ];
  }

  /// The code of the last email that reached [email].
  Future<String> codeFor(String email) async {
    final emails = await emailsTo(email);
    return RegExp(r'\b\d{6}\b').firstMatch(emails.first.body)![0]!;
  }

  Future<Map<String, dynamic>> _getMail(String path) async {
    final response = await get(Uri.parse('$_mail/api/v1/$path'));
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }

  /// Where the server really sends the browser when asked to go to [address].
  Future<String> returnAddress(String email, String address) async {
    final link = await _admin.auth.admin.generateLink(
      type: GenerateLinkType.recovery,
      email: email,
      redirectTo: address,
    );
    return link.properties.redirectTo;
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

class _Verifiers extends GotrueAsyncStorage {
  final _values = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _values[key];

  @override
  Future<void> removeItem({required String key}) async => _values.remove(key);

  @override
  Future<void> setItem({required String key, required String value}) async =>
      _values[key] = value;
}
