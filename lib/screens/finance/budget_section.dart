import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/budget.dart';
import '../../providers/finance_provider.dart';
import '../../services/budget_progress.dart';

/// Kartu progres budget bulanan pada layar keuangan, beserta dialog
/// tambah/ubah/hapus budget.
class BudgetSection extends StatelessWidget {
  const BudgetSection({super.key, required this.currency});

  final NumberFormat currency;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final progress = provider.budgetProgress;

    if (progress.isEmpty) {
      return Card(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: ListTile(
          leading: const Icon(Icons.savings_outlined),
          title: const Text('Belum ada budget'),
          subtitle: const Text('Batasi pengeluaran per kategori'),
          trailing: const Icon(Icons.add),
          onTap: () => _showBudgetDialog(context),
        ),
      );
    }

    final month = provider.monthFilter ?? _currentMonth;
    final monthLabel = DateFormat.MMMM('id_ID').format(month);

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Budget $monthLabel',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add),
                  tooltip: 'Tambah budget',
                  onPressed: () => _showBudgetDialog(context),
                ),
              ],
            ),
            for (final p in progress)
              _BudgetProgressTile(progress: p, currency: currency),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _BudgetProgressTile extends StatelessWidget {
  const _BudgetProgressTile({required this.progress, required this.currency});

  final BudgetProgress progress;
  final NumberFormat currency;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final Color barColor = progress.isOver
        ? colorScheme.error
        : progress.isWarning
            ? Colors.orange
            : colorScheme.primary;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _showBudgetDialog(context, existing: progress),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    progress.category,
                    style: Theme.of(context).textTheme.bodyMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '${currency.format(progress.spent)} / '
                  '${currency.format(progress.budgetAmount)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: progress.isOver ? colorScheme.error : null,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            LinearProgressIndicator(
              value: progress.ratio.clamp(0.0, 1.0),
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              color: barColor,
              backgroundColor: colorScheme.surfaceContainerHighest,
            ),
          ],
        ),
      ),
    );
  }
}

/// Dialog tambah/ubah budget. [existing] tidak null berarti mode ubah.
Future<void> _showBudgetDialog(
  BuildContext context, {
  BudgetProgress? existing,
}) {
  final provider = context.read<FinanceProvider>();
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _BudgetDialog(
      provider: provider,
      existing: existing,
    ),
  );
}

class _BudgetDialog extends StatefulWidget {
  const _BudgetDialog({required this.provider, required this.existing});

  final FinanceProvider provider;
  final BudgetProgress? existing;

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  late final TextEditingController _amountCtrl;
  late final TextEditingController _categoryCtrl;
  late String? _selectedCategory;
  final _formKey = GlobalKey<FormState>();

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _amountCtrl = TextEditingController(
      text: existing == null ? '' : existing.budgetAmount.toString(),
    );
    _categoryCtrl = TextEditingController(text: existing?.category ?? '');
    _selectedCategory = existing?.category;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _categoryCtrl.dispose();
    super.dispose();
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

    final id = _isEditing
        ? widget.provider.budgets
            .where((b) => b.category == widget.existing!.category)
            .map((b) => b.id)
            .firstOrNull
        : null;

    await widget.provider.saveBudget(
      category: category,
      monthlyAmount: amount,
      id: id,
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final id = widget.provider.budgets
        .where((b) => b.category == widget.existing!.category)
        .map((b) => b.id)
        .firstOrNull;
    if (id != null) await widget.provider.removeBudget(id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final categories = widget.provider.categories;

    return AlertDialog(
      title: Text(_isEditing ? 'Ubah Budget' : 'Tambah Budget'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (_isEditing || categories.isEmpty)
              TextFormField(
                controller: _categoryCtrl,
                enabled: !_isEditing,
                decoration: const InputDecoration(
                  labelText: 'Kategori',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Kategori wajib diisi' : null,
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
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Nominal bulanan (Rp)',
                border: OutlineInputBorder(),
                prefixText: 'Rp ',
              ),
              validator: (v) {
                final value =
                    int.tryParse((v ?? '').replaceAll(RegExp(r'[^0-9]'), ''));
                if (value == null || value <= 0) {
                  return 'Nominal harus lebih dari 0';
                }
                return null;
              },
            ),
          ],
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

DateTime get _currentMonth {
  final now = DateTime.now();
  return DateTime(now.year, now.month);
}
