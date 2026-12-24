import '../../domain/repositories/settings_repository.dart';
import '../datasources/local/app_database.dart';

class DriftSettingsRepository implements SettingsRepository {
  final AppDatabase _db;

  DriftSettingsRepository(this._db);

  @override
  Future<String?> getSetting(String key) => _db.settingsDao.getSetting(key);

  @override
  Future<void> setSetting(String key, String value) =>
      _db.settingsDao.setSetting(key, value);

  @override
  Stream<String?> watchSetting(String key) => _db.settingsDao.watchSetting(key);
}
