import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/finance_transaction.dart';
import '../../models/recurring_transaction.dart';
import '../../providers/finance_provider.dart';

/// Daftar aturan transaksi berulang: langganan, tagihan, dan cicilan yang
/// otomatis masuk ke daftar transaksi saat jatuh tempo.
class RecurringScreen extends StatelessWidget {
  const RecurringScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final recurrings = provider.recurrings;
    final currency = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp',
      decimalDigits: 0,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Transaksi Berulang')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showRecurringDialog(context),
        tooltip: 'Tambah berulang',
        child: const Icon(Icons.add),
      ),
      body: recurrings.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: const <Widget>[
                SizedBox(height: 64),
                Icon(Icons.event_repeat, size: 56),
                SizedBox(height: 16),
                Text(
                  'Belum ada transaksi berulang',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 8),
                Text(
                  'Atur langganan, tagihan, atau cicilan agar otomatis '
                  'tercatat saat jatuh tempo.',
                  textAlign: TextAlign.center,
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: recurrings.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final rec = recurrings[index];
                return _RecurringCard(
                  rec: rec,
                  currency: currency,
                  onEdit: () => _showRecurringDialog(context, existing: rec),
                );
              },
            ),
    );
  }
}

class _RecurringCard extends StatelessWidget {
  const _RecurringCard({
    required this.rec,
    required this.currency,
    required this.onEdit,
  });

  final RecurringTransaction rec;
  final NumberFormat currency;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final provider = context.read<FinanceProvider>();
    final dueLabel = rec.active
        ? 'Jatuh tempo ${DateFormat.yMMMd('id_ID').format(rec.nextDueAt)}'
        : 'Dijeda';

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      rec.category,
                      style: Theme.of(context).textTheme.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${rec.frequency.label} · $dueLabel',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${rec.type == FinanceTransactionType.income ? '+' : '-'}'
                '${currency.format(rec.amount)}',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: rec.type == FinanceTransactionType.income
                          ? Colors.green.shade700
                          : colorScheme.onSurface,
                    ),
              ),
              Switch(
                value: rec.active,
                onChanged: (value) => provider.updateRecurring(
                  rec.copyWith(active: value),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dialog tambah/ubah aturan berulang. [existing] tidak null = mode ubah.
Future<void> _showRecurringDialog(
  BuildContext context, {
  RecurringTransaction? existing,
}) {
  final provider = context.read<FinanceProvider>();
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _RecurringDialog(
      provider: provider,
      existing: existing,
    ),
  );
}

class _RecurringDialog extends StatefulWidget {
  const _RecurringDialog({required this.provider, required this.existing});

  final FinanceProvider provider;
  final RecurringTransaction? existing;

  @override
  State<_RecurringDialog> createState() => _RecurringDialogState();
}

class _RecurringDialogState extends State<_RecurringDialog> {
  late final TextEditingController _amountCtrl;
  late final TextEditingController _categoryCtrl;
  late final TextEditingController _noteCtrl;
  late final TextEditingController _dateCtrl;
  late FinanceTransactionType _type;
  late RecurrenceFrequency _frequency;
  DateTime _nextDueAt = DateTime.now().add(const Duration(days: 1));
  String? _selectedCategory;
  final _formKey = GlobalKey<FormState>();

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _type = existing?.type ?? FinanceTransactionType.expense;
    _frequency = existing?.frequency ?? RecurrenceFrequency.monthly;
    _nextDueAt = existing?.nextDueAt ?? DateTime.now().add(const Duration(days: 1));
    _amountCtrl = TextEditingController(
      text: existing == null ? '' : existing.amount.toString(),
    );
    _categoryCtrl = TextEditingController(text: existing?.category ?? '');
    _noteCtrl = TextEditingController(text: existing?.note ?? '');
    _dateCtrl = TextEditingController(
      text: DateFormat.yMMMd('id_ID').format(_nextDueAt),
    );
    _selectedCategory = existing?.category;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _categoryCtrl.dispose();
    _noteCtrl.dispose();
    _dateCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _nextDueAt,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    final withTime = DateTime(
      picked.year,
      picked.month,
      picked.day,
      8,
    );
    setState(() {
      _nextDueAt = withTime;
      _dateCtrl.text = DateFormat.yMMMd('id_ID').format(withTime);
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final category =
        (_selectedCategory ?? _categoryCtrl.text.trim()).trim();
    final amount = int.tryParse(
          _amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
        ) ??
        0;
    if (category.isEmpty || amount <= 0) return;

    if (_isEditing) {
      await widget.provider.updateRecurring(
        widget.existing!.copyWith(
          type: _type,
          amount: amount,
          category: category,
          note: _noteCtrl.text.trim(),
          frequency: _frequency,
          nextDueAt: _nextDueAt,
        ),
      );
    } else {
      await widget.provider.addRecurring(
        type: _type,
        amount: amount,
        category: category,
        note: _noteCtrl.text.trim(),
        frequency: _frequency,
        nextDueAt: _nextDueAt,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final id = widget.existing!.id;
    if (id != null) await widget.provider.removeRecurring(id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final categories = widget.provider.categories;

    return AlertDialog(
      title: Text(_isEditing ? 'Ubah Berulang' : 'Tambah Berulang'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SegmentedButton<FinanceTransactionType>(
                segments: const <ButtonSegment<FinanceTransactionType>>[
                  ButtonSegment(
                    value: FinanceTransactionType.expense,
                    label: Text('Keluar'),
                    icon: Icon(Icons.remove_circle_outline),
                  ),
                  ButtonSegment(
                    value: FinanceTransactionType.income,
                    label: Text('Masuk'),
                    icon: Icon(Icons.add_circle_outline),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (selection) =>
                    setState(() => _type = selection.first),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Nominal (Rp)',
                  border: OutlineInputBorder(),
                  prefixText: 'Rp ',
                ),
                validator: (v) {
                  final value = int.tryParse(
                    (v ?? '').replaceAll(RegExp(r'[^0-9]'), ''),
                  );
                  if (value == null || value <= 0) {
                    return 'Nominal harus lebih dari 0';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              if (_isEditing || categories.isEmpty)
                TextFormField(
                  controller: _categoryCtrl,
                  enabled: !_isEditing,
                  decoration: const InputDecoration(
                    labelText: 'Kategori',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Kategori wajib diisi'
                      : null,
                )
              else
                DropdownButtonFormField<String>(
                  value: _selectedCategory,
                  items: categories
                      .map((c) => DropdownMenuItem<String>(
                            value: c,
                            child: Text(c),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _selectedCategory = v),
                  decoration: const InputDecoration(
                    labelText: 'Kategori',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Pilih kategori' : null,
                ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<RecurrenceFrequency>(
                value: _frequency,
                items: RecurrenceFrequency.values
                    .map((f) => DropdownMenuItem<RecurrenceFrequency>(
                          value: f,
                          child: Text(f.label),
                        ))
                    .toList(),
                onChanged: (v) =>
                    setState(() => _frequency = v ?? _frequency),
                decoration: const InputDecoration(
                  labelText: 'Frekuensi',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _dateCtrl,
                readOnly: true,
                onTap: _pickDate,
                decoration: const InputDecoration(
                  labelText: 'Jatuh tempo berikutnya',
                  border: OutlineInputBorder(),
                  suffixIcon: Icon(Icons.calendar_month),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        if (_isEditing)
          TextButton(
            onPressed: _delete,
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Hapus'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _save, child: const Text('Simpan')),
      ],
    );
  }
}
