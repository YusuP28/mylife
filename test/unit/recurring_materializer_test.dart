import 'package:flutter_test/flutter_test.dart';

import 'package:mylife/models/finance_transaction.dart';
import 'package:mylife/models/recurring_transaction.dart';
import 'package:mylife/services/recurring_materializer.dart';

RecurringTransaction _rec({
  required DateTime nextDueAt,
  RecurrenceFrequency frequency = RecurrenceFrequency.monthly,
  FinanceTransactionType type = FinanceTransactionType.expense,
  bool active = true,
}) {
  return RecurringTransaction(
    id: 1,
    type: type,
    amount: 150000,
    category: 'Langganan',
    note: 'Internet',
    frequency: frequency,
    nextDueAt: nextDueAt,
    active: active,
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  );
}

final _now = DateTime(2026, 12, 5, 9, 0);

void main() {
  group('materializeRecurring', () {
    test('belum jatuh tempo: tanpa transaksi, nextDue tidak berubah', () {
      final result = materializeRecurring(
        _rec(nextDueAt: DateTime(2026, 12, 20, 8)),
        now: _now,
      );

      expect(result.transactions, isEmpty);
      expect(result.rec.nextDueAt, DateTime(2026, 12, 20, 8));
    });

    test('satu bulanan jatuh tempo: buat transaksi + maju satu bulan', () {
      final result = materializeRecurring(
        _rec(nextDueAt: DateTime(2026, 12, 1, 8)),
        now: _now,
      );

      expect(result.transactions, hasLength(1));
      expect(result.transactions.single.occurredAt, DateTime(2026, 12, 1, 8));
      expect(result.transactions.single.amount, 150000);
      expect(result.rec.nextDueAt, DateTime(2027, 1, 1, 8));
    });

    test('mengejar keterlambatan beberapa periode sekaligus', () {
      final result = materializeRecurring(
        _rec(nextDueAt: DateTime(2026, 10, 1, 8)),
        now: _now,
      );

      // 1 Okt, 1 Nov, 1 Des — 1 Jan 2027 masih di depan.
      expect(result.transactions, hasLength(3));
      expect(
        result.transactions.map((t) => t.occurredAt.month).toList(),
        [10, 11, 12],
      );
      expect(result.rec.nextDueAt, DateTime(2027, 1, 1, 8));
    });

    test('harian dan mingguan maju sesuai frekuensi', () {
      final daily = materializeRecurring(
        _rec(
          nextDueAt: DateTime(2026, 12, 3, 8),
          frequency: RecurrenceFrequency.daily,
        ),
        now: _now,
      );
      final weekly = materializeRecurring(
        _rec(
          nextDueAt: DateTime(2026, 11, 21, 8),
          frequency: RecurrenceFrequency.weekly,
        ),
        now: _now,
      );

      // Jatuh tempo tepat hari ini masih dihitung (08:00 < 09:00).
      expect(daily.transactions, hasLength(3)); // 3, 4, 5 Des
      expect(daily.rec.nextDueAt, DateTime(2026, 12, 6, 8));
      expect(weekly.transactions, hasLength(3)); // 21 Nov, 28 Nov, 5 Des
      expect(weekly.rec.nextDueAt, DateTime(2026, 12, 12, 8));
    });

    test('hari 31 dipatok ke akhir bulan pendek', () {
      final result = materializeRecurring(
        _rec(nextDueAt: DateTime(2026, 1, 31, 8)),
        now: DateTime(2026, 3, 5),
      );

      expect(result.transactions.first.occurredAt.day, 31); // Januari
      expect(result.transactions[1].occurredAt, DateTime(2026, 2, 28, 8));
      expect(result.rec.nextDueAt, DateTime(2026, 3, 28, 8));
    });

    test('pengaman: mengejar 2 tahun harian tidak melebihi batas', () {
      final result = materializeRecurring(
        _rec(
          nextDueAt: DateTime(2024, 12, 5, 8),
          frequency: RecurrenceFrequency.daily,
        ),
        now: _now,
      );

      expect(result.transactions, hasLength(maxOccurrencesPerRun));
    });

    test('pemasukan dan tipe tetap terbawa ke transaksi', () {
      final result = materializeRecurring(
        _rec(
          nextDueAt: DateTime(2026, 12, 1, 8),
          type: FinanceTransactionType.income,
        ),
        now: _now,
      );

      expect(result.transactions.single.type, FinanceTransactionType.income);
      expect(result.transactions.single.category, 'Langganan');
    });
  });
}
