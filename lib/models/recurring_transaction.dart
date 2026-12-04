import 'finance_transaction.dart';

/// Transaksi berulang: langganan, tagihan, atau cicilan yang otomatis
/// dimaterialisasi ke tabel transaksi setiap kali jatuh tempo.
enum RecurrenceFrequency {
  daily('Harian'),
  weekly('Mingguan'),
  monthly('Bulanan');

  const RecurrenceFrequency(this.label);

  final String label;

  static RecurrenceFrequency fromValue(Object? value) =>
      RecurrenceFrequency.values.firstWhere(
        (f) => f.name == value,
        orElse: () => RecurrenceFrequency.monthly,
      );
}

class RecurringTransaction {
  const RecurringTransaction({
    this.id,
    required this.type,
    required this.amount,
    required this.category,
    required this.note,
    required this.frequency,
    required this.nextDueAt,
    this.active = true,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final FinanceTransactionType type;

  /// Nominal per kejadian, rupiah penuh (integer, bukan desimal).
  final int amount;
  final String category;
  final String note;
  final RecurrenceFrequency frequency;

  /// Tanggal jatuh tempo berikutnya; juga menjadi sumber tanggal transaksi.
  final DateTime nextDueAt;

  /// false = dijeda: tidak dimaterialisasi sampai diaktifkan lagi.
  final bool active;
  final DateTime createdAt;
  final DateTime updatedAt;

  RecurringTransaction copyWith({
    int? id,
    FinanceTransactionType? type,
    int? amount,
    String? category,
    String? note,
    RecurrenceFrequency? frequency,
    DateTime? nextDueAt,
    bool? active,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      RecurringTransaction(
        id: id ?? this.id,
        type: type ?? this.type,
        amount: amount ?? this.amount,
        category: category ?? this.category,
        note: note ?? this.note,
        frequency: frequency ?? this.frequency,
        nextDueAt: nextDueAt ?? this.nextDueAt,
        active: active ?? this.active,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'type': type.name,
        'amount': amount,
        'category': category,
        'note': note,
        'frequency': frequency.name,
        'active': active ? 1 : 0,
        'next_due_at': nextDueAt.millisecondsSinceEpoch,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory RecurringTransaction.fromMap(Map<String, Object?> map) =>
      RecurringTransaction(
        id: map['id'] as int?,
        type: FinanceTransactionType.fromValue(map['type']),
        amount: (map['amount'] as num?)?.toInt() ?? 0,
        category: map['category'] as String? ?? '',
        note: map['note'] as String? ?? '',
        frequency: RecurrenceFrequency.fromValue(map['frequency']),
        nextDueAt: _dateFrom(map['next_due_at']),
        active: (map['active'] as int? ?? 1) == 1,
        createdAt: _dateFrom(map['created_at']),
        updatedAt: _dateFrom(map['updated_at']),
      );

  static DateTime _dateFrom(Object? value) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    return DateTime.now();
  }
}
