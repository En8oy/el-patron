import 'package:collection/collection.dart';

import '../domain/language.dart';
import 'database.dart';

const _language = 'language';

/// The choices kept on this device, which are never synced.
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  /// The chosen language, or null to follow the system. A language that this
  /// version does not know counts as none.
  Stream<AppLanguage?> watchLanguage() =>
      (_db.select(
        _db.deviceSettings,
      )..where((s) => s.key.equals(_language))).watchSingleOrNull().map(
        (row) =>
            AppLanguage.values.firstWhereOrNull((l) => l.code == row?.value),
      );

  /// Null goes back to following the system.
  Future<void> setLanguage(AppLanguage? language) async {
    if (language == null) {
      await (_db.delete(
        _db.deviceSettings,
      )..where((s) => s.key.equals(_language))).go();
      return;
    }
    await _db
        .into(_db.deviceSettings)
        .insertOnConflictUpdate(
          DeviceSettingsCompanion.insert(key: _language, value: language.code),
        );
  }
}
