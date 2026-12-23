import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import '../domain/alert.dart';
import '../domain/appearance.dart';
import '../domain/language.dart';
import '../domain/look.dart';
import 'database.dart';

const _language = 'language';
const _appearance = 'appearance';
const _style = 'style';
const _mainColor = 'main_color';
const _accentColor = 'accent_color';
const _alertsOn = 'alerts_on';
const _alertLog = 'alert_log';
const _closingTold = 'closing_told';
const _onboardingSeen = 'onboarding_seen';

/// The choices kept on this device, which are never synced.
///
/// A value that this version does not know counts as none. The language and the
/// appearance are null while they follow the system.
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

  /// Emits only when the look changes.
  Stream<Look> watchLook() =>
      (_db.select(_db.deviceSettings)
            ..where((s) => s.key.isIn([_style, _mainColor, _accentColor])))
          .watch()
          .map((rows) {
            final codes = {for (final row in rows) row.key: row.value};
            PatronColor? color(String key) => PatronColor.values
                .firstWhereOrNull((c) => c.code == codes[key]);
            return Look(
              style:
                  PatronStyle.values.firstWhereOrNull(
                    (s) => s.code == codes[_style],
                  ) ??
                  PatronStyle.comic,
              main: color(_mainColor),
              accent: color(_accentColor),
            );
          })
          .distinct();

  Future<void> setStyle(PatronStyle style) => _set(_style, style.code);

  /// Null goes back to the color of the style.
  Future<void> setMainColor(PatronColor? color) =>
      _set(_mainColor, color?.code);

  /// Null goes back to the color of the style.
  Future<void> setAccentColor(PatronColor? color) =>
      _set(_accentColor, color?.code);

  /// True until they are turned off.
  Stream<bool> watchAlertsOn() =>
      _watch(_alertsOn).map((value) => value != 'false');

  Future<void> setAlertsOn(bool on) => _set(_alertsOn, on ? null : 'false');

  /// What was answered on this device.
  Future<AlertLog> alertLog() async => AlertLog.fromJson(
    (await _select(_alertLog).getSingleOrNull())?.value ?? '',
  );

  Future<void> setAlertLog(AlertLog log) => _set(_alertLog, log.toJson());

  /// Whether the person was told that the app goes on with its window closed.
  Future<bool> closingTold() async =>
      await _select(_closingTold).getSingleOrNull() != null;

  Future<void> setClosingTold() => _set(_closingTold, 'true');

  /// Whether the app was introduced on this device, or needs no introduction.
  Future<bool> onboardingSeen() async =>
      await _select(_onboardingSeen).getSingleOrNull() != null;

  Future<void> setOnboardingSeen() => _set(_onboardingSeen, 'true');

  Stream<String?> _watch(String key) =>
      _select(key).watchSingleOrNull().map((r) => r?.value);

  SimpleSelectStatement<$DeviceSettingsTable, DeviceSettingRow> _select(
    String key,
  ) => _db.select(_db.deviceSettings)..where((s) => s.key.equals(key));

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
