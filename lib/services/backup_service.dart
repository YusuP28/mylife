import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// Service untuk backup dan restore database secara offline.
/// Tidak mengubah skema database (`_dbVersion` tetap 3).
class BackupService {
  static const String _filename = 'mylife_backup.json';
  static const String _version = '1.0';

  final Database database;

  BackupService(this.database);

  static const String _autoFilename = 'mylife_backup_auto.json';

  Future<File> _getBackupFile([String filename = _filename]) async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$filename');
  }

  /// Buat backup manual seluruh tabel ke file JSON lokal.
  Future<String> backup() async => _writeBackupTo(await _getBackupFile());

  /// Backup otomatis harian — file terpisah agar tidak menimpa backup manual.
  Future<String> backupAuto() async =>
      _writeBackupTo(await _getBackupFile(_autoFilename));

  Future<String> _writeBackupTo(File file) async {
    try {
      // Ambil semua data dari setiap tabel dengan urutan kolom yang sesuai
      // schema database_service.dart.
      final notesRows = await database.query('notes');
      final txRows = await database.query('transactions');
      final vaultRows = await database.query('vault_items');
      final budgetRows = await database.query('budgets');
      final recurringRows = await database.query('recurring_transactions');

      final Map<String, Object?> data = <String, Object?>{
        'version': _version,
        'timestamp': DateTime.now().toIso8601String(),
        'schema_version': 6,
        'tables': <String, Object?>{
          'notes': List<Object?>.from(notesRows.map((r) => r as Object?)),
          'transactions': List<Object?>.from(txRows.map((r) => r as Object?)),
          'vault_items': List<Object?>.from(vaultRows.map((r) => r as Object?)),
          'budgets': List<Object?>.from(budgetRows.map((r) => r as Object?)),
          'recurring_transactions': List<Object?>.from(
            recurringRows.map((r) => r as Object?),
          ),
        },
      };

      await file.writeAsString(jsonEncode(data));

      return file.path;
    } catch (e) {
      throw Exception('Gagal membuat backup: $e');
    }
  }

  /// Waktu backup otomatis terakhir, atau null bila belum pernah ada.
  Future<DateTime?> autoLastBackupTime() async {
    final file = await _getBackupFile(_autoFilename);
    if (!await file.exists()) return null;
    return file.lastModified();
  }

  /// Restore database dari file backup JSON.
  /// Memvalidasi struktur sebelum mengosongkan dan mengisi ulang tabel.
  Future<void> restore(String path) async {
    final file = File(path);

    if (!await file.exists()) {
      throw Exception('File backup tidak ditemukan di ${file.path}');
    }

    final raw = await file.readAsString();

    late final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException catch (e) {
      throw Exception('File backup rusak: ${e.message}');
    }

    if (decoded is! Map<String, Object?>) {
      throw Exception('Format backup tidak valid (harus JSON object)');
    }

    final Map<String, Object?> data = decoded;

    // Validasi versi
    final String? version = data['version'] as String?;
    if (version == null || version != _version) {
      throw Exception(
        'Versi backup tidak didukung. Diharapkan $_version, ditemukan: $version',
      );
    }

    // Validasi schema_version: toleransi backup lama (v3-v5, tabel baru
    // opsional) dan backup yang lebih baru dari aplikasi ditolak.
    final int? schemaVer = data['schema_version'] as int?;
    if (schemaVer == null) {
      throw Exception('Field schema_version hilang pada file backup');
    }
    if (schemaVer < 3 || schemaVer > 6) {
      throw Exception(
        'Backup dibuat untuk schema v$schemaVer, aplikasi ini mendukung v3-v6',
      );
    }

    // Validasi struktur tabel
    final dynamic rawTables = data['tables'];
    if (rawTables is! Map<String, Object?>) {
      throw Exception('Field "tables" harus berupa objek JSON');
    }
    final Map<String, Object?> tables = rawTables;

    for (final tableName in <String>['notes', 'transactions', 'vault_items']) {
      if (!tables.containsKey(tableName)) {
        throw Exception('Tabel "$tableName" tidak ditemukan di file backup');
      }
      if (tables[tableName] is! List) {
        throw Exception('Isian tabel "$tableName" harus berupa array JSON');
      }
    }

    // Ekstrak baris tabel sebagai list of map
    final List<Map<String, Object?>> noteRows = (tables['notes'] as List)
        .map((v) => v as Map<String, Object?>)
        .toList();
    final List<Map<String, Object?>> txRows = (tables['transactions'] as List)
        .map((v) => v as Map<String, Object?>)
        .toList();
    final List<Map<String, Object?>> vaultRows = (tables['vault_items'] as List)
        .map((v) => v as Map<String, Object?>)
        .toList();
    // Budget opsional: backup lama (sebelum v5) tidak membawa tabel ini.
    final List<Map<String, Object?>> budgetRows = tables['budgets'] is List
        ? (tables['budgets'] as List)
            .map((v) => v as Map<String, Object?>)
            .toList()
        : <Map<String, Object?>>[];
    // Transaksi berulang opsional: backup lama (sebelum v6) tidak membawanya.
    final List<Map<String, Object?>> recurringRows =
        tables['recurring_transactions'] is List
            ? (tables['recurring_transactions'] as List)
                .map((v) => v as Map<String, Object?>)
                .toList()
            : <Map<String, Object?>>[];

    // Lakukan restore dalam satu transaksi agar atomic
    try {
      await database.transaction((txn) async {
        await txn.delete('notes');
        await txn.delete('transactions');
        await txn.delete('vault_items');
        await txn.delete('budgets');
        await txn.delete('recurring_transactions');

        for (final row in noteRows) {
          await txn.insert('notes', row, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        for (final row in txRows) {
          await txn.insert('transactions', row, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        for (final row in vaultRows) {
          await txn.insert('vault_items', row, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        for (final row in budgetRows) {
          await txn.insert('budgets', row, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        for (final row in recurringRows) {
          await txn.insert('recurring_transactions', row, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });
    } catch (e) {
      throw Exception('Gagal melakukan restore: $e');
    }
  }

  /// Hapus file backup jika ada.
  Future<void> deleteBackup() async {
    final file = await _getBackupFile();
    if (await file.exists()) {
      await file.delete();
    }
  }

  /// Return the internal backup file path.
  Future<File> getFile() async => _getBackupFile();

  /// Cek apakah ada file backup.
  Future<bool> hasBackup() async {
    return (await _getBackupFile()).exists();
  }

  /// Mendapatkan metadata waktu backup terakhir, atau null bila tidak ada.
  Future<DateTime?> getLastBackupTime() async {
    final file = await _getBackupFile();
    if (!await file.exists()) return null;
    return file.lastModified();
  }
}
