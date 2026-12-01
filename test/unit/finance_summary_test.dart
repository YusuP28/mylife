import 'package:flutter_test/flutter_test.dart';

import 'package:mylife/models/finance_transaction.dart';
import 'package:mylife/services/finance_summary.dart';

FinanceTransaction _tx(
  int amount, {
  FinanceTransactionType type = FinanceTransactionType.expense,
  String category = '',
  DateTime? occurredAt,
}) {
  final at = occurredAt ?? DateTime(2026, 1, 1);
  return FinanceTransaction(
    type: type,
    amount: amount,
    category: category,
    note: '',
    occurredAt: at,
    createdAt: at,
    updatedAt: at,
  );
}

void main() {
  group('summarizeTransactions', () {
    final transactions = <FinanceTransaction>[
      _tx(5000000,
          type: FinanceTransactionType.income,
          category: 'Gaji',
          occurredAt: DateTime(2026, 1, 15)),
      _tx(1500000, category: 'Makan', occurredAt: DateTime(2026, 1, 20)),
      _tx(500000, category: 'Transport', occurredAt: DateTime(2026, 1, 25)),
      _tx(2000000,
          type: FinanceTransactionType.income,
          category: 'Freelance',
          occurredAt: DateTime(2026, 2, 10)),
      _tx(3000000, category: 'Belanja', occurredAt: DateTime(2026, 2, 15)),
    ];

    test('menghitung pemasukan, pengeluaran, dan saldo', () {
      final summary = summarizeTransactions(transactions);

      expect(summary.income, 7000000);
      expect(summary.expense, 5000000);
      expect(summary.net, 2000000);
      expect(summary.count, 5);
    });

    test('daftar kosong menghasilkan nol', () {
      final summary = summarizeTransactions(const <FinanceTransaction>[]);

      expect(summary.income, 0);
      expect(summary.expense, 0);
      expect(summary.net, 0);
      expect(summary.count, 0);
    });

    test('hanya pemasukan', () {
      final incomeOnly = transactions
          .where((t) => t.type == FinanceTransactionType.income)
          .toList();
      final summary = summarizeTransactions(incomeOnly);

      expect(summary.income, 7000000);
      expect(summary.expense, 0);
      expect(summary.net, 7000000);
      expect(summary.count, 2);
    });

    test('hanya pengeluaran', () {
      final expenseOnly = transactions
          .where((t) => t.type == FinanceTransactionType.expense)
          .toList();
      final summary = summarizeTransactions(expenseOnly);

      expect(summary.income, 0);
      expect(summary.expense, 5000000);
      expect(summary.net, -5000000);
      expect(summary.count, 3);
    });
  });

  group('ringkasan sadar-filter (pola visibleSummary)', () {
    final transactions = <FinanceTransaction>[
      _tx(5000000,
          type: FinanceTransactionType.income,
          category: 'Gaji',
          occurredAt: DateTime(2026, 1, 15)),
      _tx(1500000, category: 'Makan', occurredAt: DateTime(2026, 1, 20)),
      _tx(500000, category: 'Transport', occurredAt: DateTime(2026, 2, 10)),
      _tx(2000000,
          type: FinanceTransactionType.income,
          category: 'Freelance',
          occurredAt: DateTime(2026, 2, 15)),
    ];

    test('filter tipe: hanya income', () {
      final incomeOnly = transactions
          .where((t) => t.type == FinanceTransactionType.income)
          .toList();
      final summary = summarizeTransactions(incomeOnly);

      expect(summary.income, 7000000);
      expect(summary.expense, 0);
      expect(summary.net, 7000000);
    });

    test('filter kategori', () {
      final makanOnly =
          transactions.where((t) => t.category == 'Makan').toList();
      final summary = summarizeTransactions(makanOnly);

      expect(summary.income, 0);
      expect(summary.expense, 1500000);
      expect(summary.net, -1500000);
      expect(summary.count, 1);
    });

    test('filter bulan Januari', () {
      final janOnly = transactions
          .where((t) => t.occurredAt.month == 1 && t.occurredAt.year == 2026)
          .toList();
      final summary = summarizeTransactions(janOnly);

      expect(summary.income, 5000000);
      expect(summary.expense, 1500000);
      expect(summary.net, 3500000);
      expect(summary.count, 2);
    });

    test('filter bulan Februari', () {
      final febOnly = transactions
          .where((t) => t.occurredAt.month == 2 && t.occurredAt.year == 2026)
          .toList();
      final summary = summarizeTransactions(febOnly);

      expect(summary.income, 2000000);
      expect(summary.expense, 500000);
      expect(summary.net, 1500000);
      expect(summary.count, 2);
    });

    test('kombinasi filter tipe + bulan', () {
      final janExpense = transactions
          .where((t) =>
              t.type == FinanceTransactionType.expense &&
              t.occurredAt.month == 1 &&
              t.occurredAt.year == 2026)
          .toList();
      final summary = summarizeTransactions(janExpense);

      expect(summary.income, 0);
      expect(summary.expense, 1500000);
      expect(summary.net, -1500000);
      expect(summary.count, 1);
    });
  });
}
