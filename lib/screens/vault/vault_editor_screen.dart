import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/vault_item.dart';
import '../../providers/vault_lock_provider.dart';
import '../../providers/vault_provider.dart';

class VaultEditorScreen extends StatefulWidget {
  const VaultEditorScreen({super.key, this.item});

  /// null = tambah, non-null = edit
  final VaultItem? item;

  @override
  State<VaultEditorScreen> createState() => _VaultEditorScreenState();
}

/// Grid tile untuk item vault (3 kolom).
class _VaultEditorScreenState extends State<VaultEditorScreen> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _usernameCtrl;
  late final TextEditingController _passwordCtrl;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _totpUriCtrl;
  bool _saving = false;
  bool _showPassword = false;
  String? _totpCode;
  int _totpSecondsRemaining = 0;
  Timer? _totpTimer;

  bool get _isEditing => widget.item != null;

  @override
  void initState() {
    super.initState();
    final i = widget.item;
    _titleCtrl = TextEditingController(text: i?.title ?? '');
    _usernameCtrl = TextEditingController(text: i?.username ?? '');
    _passwordCtrl = TextEditingController(text: i?.password ?? '');
    _urlCtrl = TextEditingController(text: i?.url ?? '');
    _notesCtrl = TextEditingController(text: i?.notes ?? '');
    _totpUriCtrl = TextEditingController(text: i?.totpUri ?? '');
    _showPassword = false;
    _startTotpTimer();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _urlCtrl.dispose();
    _notesCtrl.dispose();
    _totpUriCtrl.dispose();
    _totpTimer?.cancel();
    super.dispose();
  }

  Future<void> _startTotpTimer() async {
    _totpTimer?.cancel();
    await _updateTotpCode();
    _totpTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      await _updateTotpCode();
    });
  }

  Future<void> _updateTotpCode() async {
    // Create a temporary item to generate TOTP
    final tempItem = VaultItem(
      id: 0,
      title: '',
      username: '',
      password: '',
      url: '',
      notes: '',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      totpUri: _totpUriCtrl.text.isEmpty ? null : _totpUriCtrl.text,
    );
    final code = await tempItem.generateTotpCode();
    setState(() {
      _totpCode = code;
      _totpSecondsRemaining = tempItem.totpSecondsRemaining;
    });
  }

  Future<void> _generatePassword() async {
    final length = await showDialog<int>(
      context: context,
      builder: (dialogContext) => _PasswordGeneratorDialog(),
    );
    if (length == null || length < 4 || length > 128) return;

    final useSymbols = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Opsi Password'),
        content: const Text('Sertakan simbol khusus (!@#\$%^&*...)?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Hanya alfanumerik')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Ya, sertakan simbol')),
        ],
      ),
    );
    if (useSymbols == null) return;

    final password = _generateRandomPassword(length, useSymbols);
    _passwordCtrl.text = password;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Password $length karakter dibuat')),
    );
  }

  String _generateRandomPassword(int length, bool useSymbols) {
    const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    const symbols = '!@#\$%^&*()-_=+[]{}|;:,.<>?';
    final pool = useSymbols ? chars + symbols : chars;
    final random = Random.secure();
    return List.generate(length, (_) => pool[random.nextInt(pool.length)]).join();
  }

  Future<void> _save() async {
    if (!context.read<VaultLockProvider>().isUnlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vault terkunci. Buka brankas dulu sebelum menyimpan.'),
        ),
      );
      return;
    }

    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Judul tidak boleh kosong')));
      return;
    }

    setState(() => _saving = true);
    try {
      final provider = context.read<VaultProvider>();
      final now = DateTime.now();
      final existing = widget.item;

      if (existing == null) {
        await provider.addItem(
          title: title,
          username: _usernameCtrl.text,
          password: _passwordCtrl.text,
          url: _urlCtrl.text,
          notes: _notesCtrl.text,
          totpUri: _totpUriCtrl.text.isEmpty ? null : _totpUriCtrl.text,
        );
      } else {
        await provider.updateItem(
          VaultItem(
            id: existing.id,
            title: title,
            username: _usernameCtrl.text,
            password: _passwordCtrl.text,
            url: _urlCtrl.text,
            notes: _notesCtrl.text,
            totpUri: _totpUriCtrl.text.isEmpty ? null : _totpUriCtrl.text,
            createdAt: existing.createdAt,
            updatedAt: now,
          ),
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copyPassword() async {
    final pw = _passwordCtrl.text;
    if (pw.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: pw));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Password disalin ke papan klip')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locked = !context.watch<VaultLockProvider>().isUnlocked;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit brankas' : 'Brankas baru'),
        actions: [
          IconButton(
            onPressed: (_saving || locked) ? null : _save,
            tooltip: 'Simpan',
            icon: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            if (locked)
              _VaultLockedBanner(onBack: () => Navigator.of(context).pop()),
            TextField(
              controller: _titleCtrl,
              enabled: !locked,
              decoration: const InputDecoration(
                labelText: 'Judul *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _usernameCtrl,
              enabled: !locked,
              decoration: const InputDecoration(
                labelText: 'Username',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _passwordCtrl,
              enabled: !locked,
              obscureText: !_showPassword,
              decoration: InputDecoration(
                labelText: 'Password',
                border: const OutlineInputBorder(),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    IconButton(
                      onPressed: _generatePassword,
                      icon: const Icon(Icons.auto_fix_high),
                      tooltip: 'Generate Password',
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() => _showPassword = !_showPassword);
                      },
                      icon: Icon(
                        _showPassword ? Icons.visibility_off : Icons.visibility,
                      ),
                    ),
                    IconButton(
                      onPressed: _copyPassword,
                      icon: const Icon(Icons.copy),
                      tooltip: 'Salin password',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // TOTP / 2FA Section
            if (_totpCode != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.verified_user, size: 20, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          'Kode 2FA (TOTP)',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${_totpSecondsRemaining}s',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onPrimary,
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      _totpCode!,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 28,
                        letterSpacing: 4,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _totpCode!));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Kode 2FA disalin')),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 18),
                          label: const Text('Salin Kode'),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => setState(() => _totpUriCtrl.clear()),
                          icon: const Icon(Icons.clear, size: 18),
                          label: const Text('Hapus TOTP'),
                          style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            // TOTP URI Input
            TextField(
              controller: _totpUriCtrl,
              enabled: !locked,
              onChanged: (_) async => await _updateTotpCode(),
              decoration: InputDecoration(
                labelText: 'TOTP URI (opsional)',
                hintText: 'otpauth://totp/...',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Format TOTP URI'),
                        content: const Text(
                          'Format standar:\n'
                          'otpauth://totp/Issuer:accountName?secret=BASE32_SECRET&issuer=Issuer\n\n'
                          'Contoh:\n'
                          'otpauth://totp/Google:user@gmail.com?secret=JBSWY3DPEHPK3PXP&issuer=Google\n\n'
                          'Dapatkan dari pengaturan 2FA layanan (QR code → manual entry).',
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Tutup')),
                        ],
                      ),
                    );
                  },
                  icon: const Icon(Icons.help_outline),
                  tooltip: 'Format TOTP URI',
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Password Generator Button
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _urlCtrl,
                    enabled: !locked,
                    decoration: const InputDecoration(
                      labelText: 'URL (opsional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _notesCtrl,
              enabled: !locked,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: (_saving || locked) ? null : _save,
              icon: const Icon(Icons.save),
              label: Text(_saving ? 'Menyimpan...' : 'Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ditampilkan di editor ketika auto-lock terjadi saat layar ini masih terbuka.
///
/// Data yang sudah diketik tidak disimpan: menyimpan saat terkunci akan gagal
/// (cipher `LockedEncryption`), jadi tombol simpan dimatikan dan pengguna
/// diarahkan kembali ke layar buka brankas.
class _VaultLockedBanner extends StatelessWidget {
  const _VaultLockedBanner({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onError = theme.colorScheme.onErrorContainer;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.lock, size: 20, color: theme.colorScheme.error),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Vault terkunci',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: onError,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Aplikasi masuk background, jadi kunci enkripsi sudah dihapus. '
            'Perubahan di layar ini tidak akan disimpan sampai brankas dibuka '
            'kembali.',
            style: TextStyle(color: onError, height: 1.4),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back),
            label: const Text('Kembali ke brankas'),
          ),
        ],
      ),
    );
  }
}

/// Dialog ganti password brankas.
///
/// Hanya bisa dipakai saat vault terbuka; verifikasi password lama tetap
/// diminta sebagai konfirmasi sebelum kunci baru diturunkan.
class _PasswordGeneratorDialog extends StatefulWidget {
  @override
  State<_PasswordGeneratorDialog> createState() => _PasswordGeneratorDialogState();
}

class _PasswordGeneratorDialogState extends State<_PasswordGeneratorDialog> {
  int _length = 16;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Generate Password'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Panjang: $_length karakter'),
          Slider(
            value: _length.toDouble(),
            min: 4,
            max: 128,
            divisions: 31,
            label: '$_length',
            onChanged: (v) => setState(() => _length = v.round()),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(context, _length), child: const Text('OK')),
      ],
    );
  }
}
