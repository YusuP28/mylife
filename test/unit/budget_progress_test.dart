import 'package:flutter_test/flutter_test.dart';

import 'package:mylife/models/budget.dart';
import 'package:mylife/models/finance_transaction.dart';
import 'package:mylife/services/budget_progress.dart';

FinanceTransaction _tx(
  int amount, {
  FinanceTransactionType type = FinanceTransactionType.expense,
  String category = 'Makan',
  DateTime? occurredAt,
}) {
  final at = occurredAt ?? DateTime(2026, 12, 5);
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

final _desember = DateTime(2026, 12, 1);

void main() {
  final budgets = <Budget>[
    const Budget(category: 'Makan', monthlyAmount: 1000000),
    const Budget(category: 'Transport', monthlyAmount: 500000),
  ];

  group('computeBudgetProgress', () {
    test('menjumlahkan pengeluaran kategori pada bulan yang sama', () {
      final progress = computeBudgetProgress(
        budgets: budgets,
        transactions: [
          _tx(300000),
          _tx(250000),
          _tx(100000, category: 'Transport'),
        ],
        month: _desember,
      );

      final makan = progress.firstWhere((p) => p.category == 'Makan');
      final transport = progress.firstWhere((p) => p.category == 'Transport');
      expect(makan.spent, 550000);
      expect(transport.spent, 100000);
    });

    test('pemasukan diabaikan meski kategorinya ber-budget', () {
      final progress = computeBudgetProgress(
        budgets: budgets,
        transactions: [
          _tx(500000, type: FinanceTransactionType.income),
        ],
        month: _desember,
      );

      expect(progress.firstWhere((p) => p.category == 'Makan').spent, 0);
    });

    test('pengeluaran bulan lain diabaikan', () {
      final progress = computeBudgetProgress(
        budgets: budgets,
        transactions: [
          _tx(400000, occurredAt: DateTime(2026, 11, 20)),
        ],
        month: _desember,
      );

      expect(progress.firstWhere((p) => p.category == 'Makan').spent, 0);
    });

    test('kategori tanpa budget diabaikan', () {
      final progress = computeBudgetProgress(
        budgets: budgets,
        transactions: [
          _tx(700000, category: 'Hiburan'),
        ],
        month: _desember,
      );

      expect(progress.any((p) => p.category == 'Hiburan'), isFalse);
    });

    test('kategori tanpa pengeluaran: spent 0 dan tidak warning', () {
      final progress = computeBudgetProgress(
        budgets: budgets,
        transactions: const [],
        month: _desember,
      );

      final transport = progress.firstWhere((p) => p.category == 'Transport');
      expect(transport.spent, 0);
      expect(transport.isWarning, isFalse);
      expect(transport.isOver, isFalse);
      expect(transport.remaining, 500000);
    });

    test('warning aktif pada pengeluaran >= 80% budget', () {
      final progress = computeBudgetProgress(
        budgets: [const Budget(category: 'Makan', monthlyAmount: 1000000)],
        transactions: [_tx(800000)],
        month: _desember,
      );

      expect(progress.single.ratio, closeTo(0.8, 0.0001));
      expect(progress.single.isWarning, isTrue);
      expect(progress.single.isOver, isFalse);
    });

    test('over budget saat melebihi batas', () {
      final progress = computeBudgetProgress(
        budgets: [const Budget(category: 'Makan', monthlyAmount: 1000000)],
        transactions: [_tx(1250000)],
        month: _desember,
      );

      expect(progress.single.isOver, isTrue);
      expect(progress.single.isWarning, isFalse);
      expect(progress.single.remaining, -250000);
      expect(progress.single.ratio, closeTo(1.25, 0.0001));
    });

    test('urutan: rasio terbesar tampil lebih dulu', () {
      final progress = computeBudgetProgress(
        budgets: budgets,
        transactions: [
          _tx(100000, category: 'Transport'), // 20%
          _tx(900000), // Makan 90%
        ],
        month: _desember,
      );

      expect(progress.first.category, 'Makan');
      expect(progress.last.category, 'Transport');
    });

    test('budget kosong menghasilkan list kosong', () {
      final progress = computeBudgetProgress(
        budgets: const [],
        transactions: [_tx(100000)],
        month: _desember,
      );

      expect(progress, isEmpty);
    });
  });
}
