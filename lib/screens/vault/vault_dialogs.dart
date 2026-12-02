import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/vault_lock_provider.dart';

class ChangePasswordDialog extends StatefulWidget {
  const ChangePasswordDialog();

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  static const int minPasswordLength = 8;

  final TextEditingController _currentCtrl = TextEditingController();
  final TextEditingController _newCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();
  bool _showPassword = false;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;

    final current = _currentCtrl.text;
    final next = _newCtrl.text;
    if (current.isEmpty) {
      setState(() => _error = 'Password lama wajib diisi');
      return;
    }
    if (next.length < minPasswordLength) {
      setState(
        () => _error = 'Password baru minimal $minPasswordLength karakter',
      );
      return;
    }
    if (next != _confirmCtrl.text) {
      setState(() => _error = 'Konfirmasi password baru tidak sama');
      return;
    }
    if (next == current) {
      setState(() => _error = 'Password baru harus berbeda dari yang lama');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final lock = context.read<VaultLockProvider>();
    final ok = await lock.changePassword(
      currentPassword: current,
      newPassword: next,
    );
    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _submitting = false;
      _error = lock.error ?? 'Gagal mengganti password';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Text('Ganti password vault'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Semua item dienkripsi ulang dengan kunci baru. Proses ini bisa '
              'memakan beberapa detik; jangan tutup aplikasi.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _currentCtrl,
              obscureText: !_showPassword,
              enabled: !_submitting,
              autofocus: true,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Password lama',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  onPressed: () {
                    setState(() => _showPassword = !_showPassword);
                  },
                  icon: Icon(
                    _showPassword ? Icons.visibility_off : Icons.visibility,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _newCtrl,
              obscureText: !_showPassword,
              enabled: !_submitting,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Password baru',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirmCtrl,
              obscureText: !_showPassword,
              enabled: !_submitting,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Ulangi password baru',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _submitting
              ? null
              : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton.icon(
          onPressed: _submitting ? null : _submit,
          icon: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.password),
          label: Text(_submitting ? 'Memproses...' : 'Ganti'),
        ),
      ],
    );
  }
}

/// Dialog konfirmasi password sebelum mengaktifkan buka cepat (4C-A).
class QuickUnlockPasswordDialog extends StatefulWidget {
  const QuickUnlockPasswordDialog();

  @override
  State<QuickUnlockPasswordDialog> createState() =>
      _QuickUnlockPasswordDialogState();
}

class _QuickUnlockPasswordDialogState
    extends State<QuickUnlockPasswordDialog> {
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _showPassword = false;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final password = _passwordCtrl.text;
    if (password.isEmpty) return;
    Navigator.of(context).pop(password);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Text('Aktifkan buka cepat'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Kunci acak 32 byte disimpan di Keystore perangkat dan data brankas '
            'dienkripsi ulang dengan kunci itu. Password tetap bisa dipakai '
            'sebagai cadangan.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _passwordCtrl,
            obscureText: !_showPassword,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Password brankas',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() => _showPassword = !_showPassword);
                },
                icon: Icon(
                  _showPassword ? Icons.visibility_off : Icons.visibility,
                ),
              ),
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.fingerprint),
          label: const Text('Aktifkan'),
        ),
      ],
    );
  }
}

/// Dialog untuk generate password acak.
