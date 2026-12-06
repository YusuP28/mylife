import 'backup_service.dart';
import 'database_service.dart';
import 'preferences_service.dart';

/// Backup otomatis harian: dieksekusi saat app dibuka bila diaktifkan dan
/// backup terakhir lebih tua dari 24 jam.
///
/// shortcut: tanpa WorkManager/alarm — pola pemakaian app yang rutin dibuka
/// membuat jadwal harian cukup; naikkan ke background worker bila Bos mulai
/// jarang membuka app.
class AutoBackupService {
  static const Duration interval = Duration(hours: 24);

  /// Murni agar mudah diuji: backup dianggap jatuh tempo bila belum pernah
  /// ada, atau terakhir lebih tua dari [interval].
  static bool isDue(DateTime? lastBackup, DateTime now) {
    if (lastBackup == null) return true;
    return now.difference(lastBackup) >= interval;
  }

  /// Jalankan bila jatuh tempo. Mengembalikan path file bila backup dibuat,
  /// null bila dilewati (fitur nonaktif atau belum jatuh tempo).
  static Future<String?> runIfDue({DateTime? now}) async {
    final prefs = PreferencesService();
    if (!await prefs.getBool(PreferencesService.kAutoBackupEnabled)) {
      return null;
    }

    final backup = BackupService(await DatabaseService.instance.database);
    final last = await backup.autoLastBackupTime();
    final checkAt = now ?? DateTime.now();
    if (!isDue(last, checkAt)) return null;

    return backup.backupAuto();
  }
}
