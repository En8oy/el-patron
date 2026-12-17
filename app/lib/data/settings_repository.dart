import 'package:collection/collection.dart';

import '../domain/appearance.dart';
import '../domain/language.dart';
import 'database.dart';

const _language = 'language';
const _appearance = 'appearance';

/// The choices kept on this device, which are never synced.
///
/// Each one is null while it follows the system. A value that this version does
/// not know counts as none.
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  Stream<AppLanguage?> watchLanguage() => _watch(
    _language,
  ).map((code) => AppLanguage.values.firstWhereOrNull((l) => l.code == code));

  /// Null goes back to following the system.
  Future<void> setLanguage(AppLanguage? language) =>
      _set(_language, language?.code);

  Stream<Appearance?> watchAppearance() => _watch(_appearance)
      .map((code) => Appearance.values.firstWhereOrNull((a) => a.code == code));

  /// Null goes back to following the system.
  Future<void> setAppearance(Appearance? appearance) =>
      _set(_appearance, appearance?.code);

  Stream<String?> _watch(String key) => (_db.select(
    _db.deviceSettings,
  )..where((s) => s.key.equals(key))).watchSingleOrNull().map((r) => r?.value);

  Future<void> _set(String key, String? value) async {
    if (value == null) {
      await (_db.delete(
        _db.deviceSettings,
      )..where((s) => s.key.equals(key))).go();
      return;
    }
    await _db
        .into(_db.deviceSettings)
        .insertOnConflictUpdate(
          DeviceSettingsCompanion.insert(key: key, value: value),
        );
  }
}
