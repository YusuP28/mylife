import '../models/finance_transaction.dart';
import '../models/recurring_transaction.dart';

/// Hasil materialisasi satu aturan berulang: transaksi yang jatuh tempo
/// dan aturan dengan `nextDueAt` yang sudah maju.
class RecurringMaterialization {
  const RecurringMaterialization({required this.rec, required this.transactions});

  final RecurringTransaction rec;
  final List<FinanceTransaction> transactions;
}

/// Pengaman: satu aturan maksimal dibuat sebanyak ini per kali buka app,
/// supaya data tanggal rusak (mis. 10 tahun ke belakang) tidak membanjiri
/// database dalam satu putaran.
const int maxOccurrencesPerRun = 400;

/// Buat transaksi untuk semua jatuh tempo [rec] yang sudah lewat atau
/// tepat [now], lalu majukan `nextDueAt`. Idempoten: bila tidak ada yang
/// jatuh tempo, hasilnya kosong dan `nextDueAt` tidak berubah.
RecurringMaterialization materializeRecurring(
  RecurringTransaction rec, {
  required DateTime now,
}) {
  var next = rec.nextDueAt;
  final txs = <FinanceTransaction>[];
  var guard = 0;

  while (!next.isAfter(now) && guard < maxOccurrencesPerRun) {
    txs.add(FinanceTransaction(
      type: rec.type,
      amount: rec.amount,
      category: rec.category,
      note: rec.note,
      occurredAt: next,
      createdAt: now,
      updatedAt: now,
    ));
    next = _advance(next, rec.frequency);
    guard++;
  }

  return RecurringMaterialization(
    rec: rec.copyWith(nextDueAt: next, updatedAt: now),
    transactions: txs,
  );
}

DateTime _advance(DateTime from, RecurrenceFrequency frequency) {
  switch (frequency) {
    case RecurrenceFrequency.daily:
      return from.add(const Duration(days: 1));
    case RecurrenceFrequency.weekly:
      return from.add(const Duration(days: 7));
    case RecurrenceFrequency.monthly:
      return _advanceMonthly(from);
  }
}

/// Maju satu bulan mempertahankan jam; bila hari melebihi akhir bulan
/// target (mis. 31 -> Februari), dipatok ke hari terakhir bulan tersebut.
///
/// shortcut: tanggal beruntun dirantai dari kejadian terakhir, bukan dari
/// hari jangkar awal (31 Jan -> 28 Feb -> 28 Mar). Naikkan ke jangkar bila
/// perilaku drift jadi masalah.
DateTime _advanceMonthly(DateTime from) {
  final targetMonth = DateTime(from.year, from.month + 1);
  final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
  final day = from.day > lastDay ? lastDay : from.day;
  return DateTime(
    targetMonth.year,
    targetMonth.month,
    day,
    from.hour,
    from.minute,
    from.second,
  );
}
