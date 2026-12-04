/// Budget nominal bulanan untuk satu kategori pengeluaran.
///
/// Satu budget per kategori (kolom `category` UNIQUE di database).
class Budget {
  const Budget({
    this.id,
    required this.category,
    required this.monthlyAmount,
  });

  final int? id;
  final String category;

  /// Batas pengeluaran per bulan, rupiah penuh (integer, bukan desimal).
  final int monthlyAmount;

  Budget copyWith({int? id, String? category, int? monthlyAmount}) => Budget(
        id: id ?? this.id,
        category: category ?? this.category,
        monthlyAmount: monthlyAmount ?? this.monthlyAmount,
      );

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'category': category,
        'monthly_amount': monthlyAmount,
      };

  factory Budget.fromMap(Map<String, Object?> map) => Budget(
        id: map['id'] as int?,
        category: map['category'] as String? ?? '',
        monthlyAmount: (map['monthly_amount'] as num?)?.toInt() ?? 0,
      );
}
