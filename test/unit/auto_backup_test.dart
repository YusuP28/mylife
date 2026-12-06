import 'package:flutter_test/flutter_test.dart';

import 'package:mylife/services/auto_backup_service.dart';

void main() {
  group('AutoBackupService.isDue', () {
    final now = DateTime(2026, 12, 6, 9);

    test('belum pernah backup -> jatuh tempo', () {
      expect(AutoBackupService.isDue(null, now), isTrue);
    });

    test('backup kurang dari 24 jam -> belum jatuh tempo', () {
      expect(
        AutoBackupService.isDue(
          now.subtract(const Duration(hours: 2)),
          now,
        ),
        isFalse,
      );
    });

    test('backup tepat 24 jam -> jatuh tempo', () {
      expect(
        AutoBackupService.isDue(
          now.subtract(const Duration(hours: 24)),
          now,
        ),
        isTrue,
      );
    });

    test('backup lebih tua dari 24 jam -> jatuh tempo', () {
      expect(
        AutoBackupService.isDue(
          now.subtract(const Duration(days: 3)),
          now,
        ),
        isTrue,
      );
    });
  });
}
