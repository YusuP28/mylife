import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../models/budget.dart';
import '../models/finance_transaction.dart';
import '../models/recurring_transaction.dart';
import '../services/budget_progress.dart';
import '../services/database_service.dart';
import '../services/finance_summary.dart';
import '../services/recurring_materializer.dart';
import '../services/widget_snapshot_service.dart';

class FinanceProvider extends ChangeNotifier {
  FinanceProvider({DatabaseService? service})
      : _service = service ?? DatabaseService.instance;

  final DatabaseService _service;

  List<FinanceTransaction> _transactions = <FinanceTransaction>[];
  List<Budget> _budgets = <Budget>[];
  List<RecurringTransaction> _recurrings = <RecurringTransaction>[];
  bool _loading = false;
  String? _error;
  String _query = '';
  FinanceTransactionType? _typeFilter;
  DateTime? _monthFilter;
  String? _categoryFilter;

  List<FinanceTransaction> get transactions =>
      List<FinanceTransaction>.unmodifiable(_transactions);
  List<Budget> get budgets => List<Budget>.unmodifiable(_budgets);

  /// Aturan berulang, jatuh tempo terdekat lebih dulu (yang dijeda paling
  /// akhir).
  List<RecurringTransaction> get recurrings {
    final sorted = List<RecurringTransaction>.of(_recurrings)
      ..sort((a, b) {
        if (a.active != b.active) return a.active ? -1 : 1;
        return a.nextDueAt.compareTo(b.nextDueAt);
      });
    return List<RecurringTransaction>.unmodifiable(sorted);
  }

  /// Progres budget untuk bulan yang sedang dilihat: bulan terpilih bila
  /// filter bulan aktif, kalau tidak bulan berjalan.
  List<BudgetProgress> get budgetProgress => computeBudgetProgress(
        budgets: _budgets,
        transactions: _transactions,
        month: _monthFilter ?? _currentMonth,
      );

  static DateTime get _currentMonth {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }
  bool get loading => _loading;
  String? get error => _error;
  String get query => _query;
  FinanceTransactionType? get typeFilter => _typeFilter;
  DateTime? get monthFilter => _monthFilter;
  String? get categoryFilter => _categoryFilter;

  bool get hasActiveFilter =>
      _query.trim().isNotEmpty ||
      _typeFilter != null ||
      _monthFilter != null ||
      _categoryFilter != null;

  /// Kategori unik (tanpa string kosong), terurut abjad.
  List<String> get categories {
    final names = <String>{};
    for (final tx in _transactions) {
      final name = tx.category.trim();
      if (name.isNotEmpty) names.add(name);
    }
    return names.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  /// Bulan unik dari transaksi (hari pertama bulan), terbaru dulu.
  List<DateTime> get months {
    final byKey = <int, DateTime>{};
    for (final tx in _transactions) {
      final month = DateTime(tx.occurredAt.year, tx.occurredAt.month);
      byKey[month.year * 12 + month.month] = month;
    }
    return byKey.values.toList()..sort((a, b) => b.compareTo(a));
  }

  /// Transaksi setelah difilter pencarian, tipe, bulan, dan kategori.
  List<FinanceTransaction> get visibleTransactions {
    final keyword = _query.trim().toLowerCase();
    return _transactions.where((tx) {
      if (_typeFilter != null && tx.type != _typeFilter) return false;
      if (_monthFilter != null &&
          (tx.occurredAt.year != _monthFilter!.year ||
              tx.occurredAt.month != _monthFilter!.month)) {
        return false;
      }
      if (_categoryFilter != null && tx.category != _categoryFilter) {
        return false;
      }
      if (keyword.isEmpty) return true;
      final haystack = '${tx.category} ${tx.note} ${tx.amount}'.toLowerCase();
      return haystack.contains(keyword);
    }).toList(growable: false);
  }

  /// Ringkasan transaksi yang sedang tampil, mengikuti filter aktif.
  FinanceSummary get visibleSummary =>
      summarizeTransactions(visibleTransactions);

  /// Ringkasan bulanan untuk semua transaksi (terbaru dulu).
  /// Format: [Bulan] -> {income, expense, net}
  Map<DateTime, FinanceSummary> get monthlySummaries {
    final result = <DateTime, FinanceSummary>{};
    for (final tx in _transactions) {
      final key = DateTime(tx.occurredAt.year, tx.occurredAt.month);
      final existing = result[key] ?? const FinanceSummary(income: 0, expense: 0, count: 0);
      final newIncome = tx.isIncome ? existing.income + tx.amount : existing.income;
      final newExpense = !tx.isIncome ? existing.expense + tx.amount : existing.expense;
      final newCount = existing.count + 1;
      result[key] = FinanceSummary(income: newIncome, expense: newExpense, count: newCount);
    }
    return Map<DateTime, FinanceSummary>.fromEntries(
      result.entries.toList()..sort((a, b) => b.key.compareTo(a.key)),
    );
  }

  /// Cek apakah transaksi bertanda berulang (shadow metadata `#rec:`).
  static bool isRecurring(FinanceTransaction tx) {
    return tx.note.contains('#rec:');
  }

  /// Dapatkan frekuensi recurring dari transaksi (default: 'bulanan').
  static String getRecurringFrequency(FinanceTransaction tx) {
    final pattern = RegExp(r'#rec:(\w+)');
    final match = pattern.firstMatch(tx.note);
    return match?.group(1) ?? 'bulanan';
  }

  void setQuery(String value) {
    if (_query == value) return;
    _query = value;
    notifyListeners();
  }

  void setTypeFilter(FinanceTransactionType? value) {
    if (_typeFilter == value) return;
    _typeFilter = value;
    notifyListeners();
  }

  void setMonthFilter(DateTime? value) {
    final normalized = value == null ? null : DateTime(value.year, value.month);
    if (_monthFilter == normalized) return;
    _monthFilter = normalized;
    notifyListeners();
  }

  void setCategoryFilter(String? value) {
    final normalized = (value == null || value.isEmpty) ? null : value;
    if (_categoryFilter == normalized) return;
    _categoryFilter = normalized;
    notifyListeners();
  }

  void resetFilters() {
    if (!hasActiveFilter) return;
    _query = '';
    _typeFilter = null;
    _monthFilter = null;
    _categoryFilter = null;
    notifyListeners();
  }

  double get balance => _transactions.fold<double>(
      0,
      (sum, tx) =>
          sum + (tx.isIncome ? tx.amount : -tx.amount),
    );

  int get totalIncome => _transactions
      .where((tx) => tx.isIncome)
      .fold<int>(0, (sum, tx) => sum + tx.amount);

  int get totalExpense => _transactions
      .where((tx) => !tx.isIncome)
      .fold<int>(0, (sum, tx) => sum + tx.amount);

  Future<void> loadTransactions({DateTime? from, DateTime? to}) async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      _transactions = await _service.getTransactions(
        from: from,
        to: to,
      );
      await loadBudgets();
      await _loadRecurringsAndMaterialize();
      await _updateWidgetSnapshot();
    } catch (e) {
      _error = 'Gagal memuat transaksi: $e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> addTransaction({
    required FinanceTransactionType type,
    required int amount,
    required String category,
    required String note,
    required DateTime occurredAt,
  }) async {
    final now = DateTime.now();
    await _service.insertTransaction(
      FinanceTransaction(
        type: type,
        amount: amount,
        category: category,
        note: note,
        occurredAt: occurredAt,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await loadTransactions();
  }

  Future<void> updateTransaction(FinanceTransaction tx) async {
    await _service.updateTransaction(
      FinanceTransaction(
        id: tx.id,
        type: tx.type,
        amount: tx.amount,
        category: tx.category,
        note: tx.note,
        occurredAt: tx.occurredAt,
        createdAt: tx.createdAt,
        updatedAt: DateTime.now(),
      ),
    );
    await loadTransactions();
  }

  Future<void> deleteTransaction(int id) async {
    await _service.deleteTransaction(id);
    await loadTransactions();
  }

  /// Menghapus SEMUA transaksi (reset data).
  Future<void> clearAllTransactions() async {
    await _service.clearTransactions();
    await loadTransactions();
  }

  // === Budget ===

  Future<void> loadBudgets() async {
    try {
      _budgets = await _service.getBudgets();
      notifyListeners();
    } catch (e) {
      _error = 'Gagal memuat budget: $e';
      notifyListeners();
    }
  }

  /// Tambah atau ubah budget satu kategori.
  Future<void> saveBudget({
    required String category,
    required int monthlyAmount,
    int? id,
  }) async {
    try {
      await _service.upsertBudget(
        Budget(id: id, category: category, monthlyAmount: monthlyAmount),
      );
      await loadBudgets();
    } catch (e) {
      _error = 'Gagal menyimpan budget: $e';
      notifyListeners();
    }
  }

  Future<void> removeBudget(int id) async {
    try {
      await _service.deleteBudget(id);
      await loadBudgets();
    } catch (e) {
      _error = 'Gagal menghapus budget: $e';
      notifyListeners();
    }
  }

  // === Transaksi Berulang ===

  Future<void> _loadRecurringsAndMaterialize() async {
    try {
      _recurrings = await _service.getRecurrings();
      await materializeRecurrings();
    } catch (e) {
      _error = 'Gagal memuat transaksi berulang: $e';
      notifyListeners();
    }
  }

  /// Buat transaksi untuk semua aturan yang jatuh tempo, lalu muat ulang
  /// daftar transaksi. Aman dipanggil berulang (idempoten).
  Future<void> materializeRecurrings() async {
    final now = DateTime.now();
    var changed = false;

    for (final rec in _recurrings.where((r) => r.active)) {
      final result = materializeRecurring(rec, now: now);
      if (result.transactions.isEmpty) continue;
      await _service.applyRecurringMaterialization(
        result.rec,
        result.transactions,
      );
      changed = true;
    }

    if (changed) {
      _recurrings = await _service.getRecurrings();
      _transactions = await _service.getTransactions();
      notifyListeners();
    }
  }

  /// Tambah aturan berulang baru.
  Future<void> addRecurring({
    required FinanceTransactionType type,
    required int amount,
    required String category,
    required String note,
    required RecurrenceFrequency frequency,
    required DateTime nextDueAt,
  }) async {
    try {
      final now = DateTime.now();
      await _service.insertRecurring(
        RecurringTransaction(
          type: type,
          amount: amount,
          category: category,
          note: note,
          frequency: frequency,
          nextDueAt: nextDueAt,
          createdAt: now,
          updatedAt: now,
        ),
      );
      _recurrings = await _service.getRecurrings();
      notifyListeners();
    } catch (e) {
      _error = 'Gagal menambah transaksi berulang: $e';
      notifyListeners();
    }
  }

  Future<void> updateRecurring(RecurringTransaction rec) async {
    try {
      await _service.updateRecurring(
        rec.copyWith(updatedAt: DateTime.now()),
      );
      _recurrings = await _service.getRecurrings();
      notifyListeners();
    } catch (e) {
      _error = 'Gagal mengubah transaksi berulang: $e';
      notifyListeners();
    }
  }

  Future<void> removeRecurring(int id) async {
    try {
      await _service.deleteRecurring(id);
      _recurrings = await _service.getRecurrings();
      notifyListeners();
    } catch (e) {
      _error = 'Gagal menghapus transaksi berulang: $e';
      notifyListeners();
    }
  }

  /// Perbarui widget layar utama: saldo total + ringkasan bulan berjalan.
  Future<void> _updateWidgetSnapshot() async {
    final now = DateTime.now();
    final monthTransactions = _transactions.where(
      (tx) => tx.occurredAt.year == now.year && tx.occurredAt.month == now.month,
    );
    final summary = summarizeTransactions(monthTransactions);
    final currency = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp',
      decimalDigits: 0,
    );
    const months = <String>[
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
    ];
    await WidgetSnapshotService.update(
      monthLabel: '${months[now.month - 1]} ${now.year}',
      balance: currency.format(balance),
      income: '+ ${currency.format(summary.income)}',
      expense: '- ${currency.format(summary.expense)}',
    );
  }
}