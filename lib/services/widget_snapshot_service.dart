import 'package:home_widget/home_widget.dart';

/// Kirim ringkasan keuangan ke widget layar utama Android.
///
/// Data mengalir lewat SharedPreferences "HomeWidgetPreferences" (pola
/// bawaan home_widget), lalu [HomeWidget.updateWidget] memicu ulang
/// [SummaryWidgetProvider] di sisi Kotlin.
class WidgetSnapshotService {
  static const String _providerName = 'SummaryWidgetProvider';

  static const String _keyMonth = 'widget_month';
  static const String _keyBalance = 'widget_balance';
  static const String _keyIncome = 'widget_income';
  static const String _keyExpense = 'widget_expense';

  /// Semua nilai sudah terformat dari sisi Dart (mis. "Rp 1.234.567").
  static Future<void> update({
    required String monthLabel,
    required String balance,
    required String income,
    required String expense,
  }) async {
    try {
      await HomeWidget.saveWidgetData<String>(_keyMonth, monthLabel);
      await HomeWidget.saveWidgetData<String>(_keyBalance, balance);
      await HomeWidget.saveWidgetData<String>(_keyIncome, income);
      await HomeWidget.saveWidgetData<String>(_keyExpense, expense);
      await HomeWidget.updateWidget(name: _providerName);
    } on Exception catch (_) {
      // Platform channel tidak tersedia (mis. saat flutter test) —
      // widget tetap menampilkan data terakhir yang berhasil terkirim.
    }
  }
}
