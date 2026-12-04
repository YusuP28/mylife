import '../models/budget.dart';
import '../models/finance_transaction.dart';

/// Progres pengeluaran satu kategori terhadap budget bulanannya.
class BudgetProgress {
  const BudgetProgress({
    required this.category,
    required this.budgetAmount,
    required this.spent,
  });

  final String category;
  final int budgetAmount;
  final int spent;

  /// 0.0 s.d. bisa lebih dari 1.0 saat pengeluaran melebihi budget.
  double get ratio => budgetAmount <= 0 ? 0 : spent / budgetAmount;

  /// Negatif berarti sudah melebihi batas.
  int get remaining => budgetAmount - spent;

  bool get isOver => spent > budgetAmount;

  /// Hampir habis (>= 80%) tapi belum melewati batas.
  bool get isWarning => !isOver && ratio >= 0.8;
}

/// Meringkas pengeluaran per kategori pada [month] (hari pertama bulan),
/// lalu memetakan ke tiap budget. Kategori tanpa budget diabaikan.
List<BudgetProgress> computeBudgetProgress({
  required List<Budget> budgets,
  required Iterable<FinanceTransaction> transactions,
  required DateTime month,
}) {
  final budgetByCategory = <String, Budget>{
    for (final b in budgets) b.category: b,
  };

  final spentByCategory = <String, int>{};
  for (final tx in transactions) {
    if (tx.isIncome) continue;
    if (!budgetByCategory.containsKey(tx.category)) continue;
    if (tx.occurredAt.year != month.year ||
        tx.occurredAt.month != month.month) {
      continue;
    }
    spentByCategory[tx.category] =
        (spentByCategory[tx.category] ?? 0) + tx.amount;
  }

  final result = <BudgetProgress>[];
  for (final budget in budgets) {
    result.add(BudgetProgress(
      category: budget.category,
      budgetAmount: budget.monthlyAmount,
      spent: spentByCategory[budget.category] ?? 0,
    ));
  }
  // Paling kritis dulu, supaya yang perlu perhatian tampil di atas.
  result.sort((a, b) => b.ratio.compareTo(a.ratio));
  return result;
}
