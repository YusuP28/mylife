import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Layanan preferensi sederhana berbasis file JSON lokal.
/// Menyimpan key-value pair string; serialisasi otomatis ke/dari disk.
class PreferencesService {
  static const String _filename = 'preferences.json';

  Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_filename');
  }

  Future<Map<String, String>> _load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return <String, String>{};
      final raw = await f.readAsString();
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return Map<String, String>.from(decoded);
    } catch (_) {
      // Fallback: file korup atau JSON tidak valid — kembalikan kosong.
      return <String, String>{};
    }
  }

  Future<void> _save(Map<String, String> prefs) async {
    final f = await _file();
    final tmp = File('${f.path}.tmp');
    try {
      await tmp.writeAsString(jsonEncode(prefs));
      await tmp.rename(f.path);
    } catch (_) {
      // Jika rename gagal (mis. disk penuh), hapus file sementara.
      try {
        await tmp.delete();
      } catch (_) {
        // Abaikan: file sementara mungkin sudah tidak ada.
      }
    }
  }

  Future<String?> getString(String key) async {
    final prefs = await _load();
    return prefs[key];
  }

  Future<void> setString(String key, String value) async {
    final prefs = await _load();
    prefs[key] = value;
    await _save(prefs);
  }

  Future<void> removeString(String key) async {
    final prefs = await _load();
    prefs.remove(key);
    await _save(prefs);
  }

  Future<bool> getBool(String key) async => await getString(key) == '1';

  Future<void> setBool(String key, {required bool value}) async {
    await setString(key, value ? '1' : '0');
  }

  static const String kThemeMode = 'theme_mode';
  static const String kAutoBackupEnabled = 'auto_backup_enabled';
}
