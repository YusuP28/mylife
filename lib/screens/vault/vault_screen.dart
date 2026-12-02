import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/vault_item.dart';
import '../../providers/vault_lock_provider.dart';
import '../../providers/vault_provider.dart';
import 'vault_dialogs.dart';
import 'vault_editor_screen.dart';
import 'vault_lock_screen.dart';

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  late final TextEditingController _searchController;
  final Map<int, bool> _visiblePasswords = {};
  bool _showGrid = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.read<VaultLockProvider>().isUnlocked) {
        context.read<VaultProvider>().loadItems();
      }
    });
  }

  /// Dipanggil setelah buat password atau unlock berhasil.
  Future<bool> _openVault(Future<bool> action) async {
    final ok = await action;
    if (!ok || !mounted) return ok;

    _visiblePasswords.clear();
    _searchController.clear();
    await context.read<VaultProvider>().loadItems();
    if (!mounted) return ok;

    final migrated = context.read<VaultLockProvider>().migratedRows;
    if (migrated > 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$migrated item lama dienkripsi')));
    }
    return ok;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _togglePasswordVisibility(int id) {
    setState(() {
      _visiblePasswords[id] = !(_visiblePasswords[id] ?? false);
    });
  }

  void _openEditor([VaultItem? item]) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => VaultEditorScreen(item: item)),
    );
  }

  Future<void> _openChangePassword() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => const ChangePasswordDialog(),
    );
    if (changed != true || !mounted) return;

    // Muat ulang dari database: bukti bahwa semua baris benar-benar bisa
    // didekripsi dengan kunci baru.
    await context.read<VaultProvider>().loadItems();
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Password vault berhasil diganti')),
    );
  }

  Future<void> _openEnableQuickUnlock() async {
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const QuickUnlockPasswordDialog(),
    );
    if (password == null || !mounted) return;

    final lock = context.read<VaultLockProvider>();
    final ok = await lock.enableQuickUnlock(password);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Buka cepat aktif: kunci acak disimpan di Keystore'
              : lock.error ?? 'Gagal mengaktifkan buka cepat',
        ),
      ),
    );
  }

  Future<void> _disableQuickUnlock() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Nonaktifkan buka cepat'),
        content: const Text(
          'Kunci perangkat akan dihapus. Data tetap terenkripsi dan bisa '
          'dibuka dengan password brankas.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Nonaktifkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final lock = context.read<VaultLockProvider>();
    final ok = await lock.disableQuickUnlock();
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Buka cepat dinonaktifkan'
              : lock.error ?? 'Gagal menonaktifkan buka cepat',
        ),
      ),
    );
  }

  Future<void> _confirmDelete(VaultItem item) async {
    final id = item.id;
    if (id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus brankas'),
        content: Text(
          'Hapus "${item.title}"? Tindakan ini tidak bisa dibatalkan.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await context.read<VaultProvider>().deleteItem(id);
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = context.watch<VaultLockProvider>();
    if (!lock.isUnlocked) {
      return VaultLockScreen(
        hasPassword: lock.hasPassword,
        hasQuickUnlock: lock.hasQuickUnlock,
        busy: lock.busy,
        error: lock.error,
        onCreate: (password) => _openVault(lock.createPassword(password)),
        onUnlock: (password) => _openVault(lock.unlock(password)),
        onUnlockWithDevice: () => _openVault(lock.unlockWithDeviceKey()),
      );
    }

    final provider = context.watch<VaultProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vault'),
        actions: <Widget>[
          IconButton(
            icon: Icon(_showGrid ? Icons.view_list : Icons.grid_view),
            tooltip: _showGrid ? 'Tampilan daftar' : 'Tampilan grid',
            onPressed: () => setState(() => _showGrid = !_showGrid),
          ),
          PopupMenuButton<String>(
            tooltip: 'Opsi brankas',
            onSelected: (value) {
              if (value == 'change') _openChangePassword();
              if (value == 'enable') _openEnableQuickUnlock();
              if (value == 'disable') _disableQuickUnlock();
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'change',
                child: Text('Ganti password'),
              ),
              if (lock.hasQuickUnlock)
                const PopupMenuItem<String>(
                  value: 'disable',
                  child: Text('Nonaktifkan buka cepat'),
                )
              else
                const PopupMenuItem<String>(
                  value: 'enable',
                  child: Text('Aktifkan buka cepat'),
                ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditor(),
        tooltip: 'Tambah brankas',
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: <Widget>[
          if (provider.error != null)
            Container(
              width: double.infinity,
              color: theme.colorScheme.errorContainer,
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.error_outline,
                    color: theme.colorScheme.error,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      provider.error!,
                      style: TextStyle(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => provider.loadItems(),
                    child: const Text('Refresh'),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: provider.setSearchQuery,
              decoration: InputDecoration(
                hintText: 'Cari brankas...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: provider.hasActiveSearch
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: 'Bersihkan',
                        onPressed: () {
                          _searchController.clear();
                          provider.clearSearch();
                        },
                      )
                    : null,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          if (provider.hasActiveSearch &&
              !provider.loading &&
              provider.visibleItems.isEmpty)
            _NoResultsSearch(
              query: provider.searchQuery,
              onClear: () {
                provider.clearSearch();
                _searchController.clear();
              },
            ),
          Expanded(
            child: provider.loading
                ? const Center(child: CircularProgressIndicator())
                : provider.visibleItems.isEmpty
                ? _EmptyState(onAdd: () => _openEditor())
                : _showGrid
                ? _buildGridView(provider.visibleItems)
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                    itemCount: provider.visibleItems.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = provider.visibleItems[index];
                      return _VaultItemTile(
                        item: item,
                        onEdit: () => _openEditor(item),
                        onDelete: () => _confirmDelete(item),
                        isVisible: _visiblePasswords[item.id ?? -1] ?? false,
                        onToggleVisibility: () {
                          final id = item.id;
                          if (id != null) _togglePasswordVisibility(id);
                        },
                        onCopy: () {
                          final pw = item.password;
                          if (pw.isEmpty) return;
                          Clipboard.setData(ClipboardData(text: pw));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Password disalin ke papan klip'),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildGridView(List<VaultItem> items) {
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final isVisible = _visiblePasswords[item.id ?? -1] ?? false;
        return _GridItemTile(
          item: item,
          isVisible: isVisible,
          onTap: () => _openEditor(item),
          onDelete: () => _confirmDelete(item),
          onToggle: () => _togglePasswordVisibility(item.id ?? -1),
          onCopy: () {
            final pw = item.password;
            if (pw.isEmpty) return;
            Clipboard.setData(ClipboardData(text: pw));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Password disalin ke papan klip')),
            );
          },
        );
      },
    );
  }
}

class _NoResultsSearch extends StatelessWidget {
  const _NoResultsSearch({required this.query, required this.onClear});

  final String query;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.search_off,
            size: 56,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(
            'Tidak ada hasil untuk "$query"',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: onClear,
            icon: const Icon(Icons.clear),
            label: const Text('Bersihkan pencarian'),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.vpn_key_outlined,
            size: 64,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text('Belum ada item brankas', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            'Tekan tombol + untuk menambah data sensitif pertama.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: const Text('Tambah brankas'),
          ),
        ],
      ),
    );
  }
}

class _VaultItemTile extends StatelessWidget {
  const _VaultItemTile({
    required this.item,
    required this.onEdit,
    required this.onDelete,
    required this.isVisible,
    required this.onToggleVisibility,
    required this.onCopy,
  });

  final VaultItem item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool isVisible;
  final VoidCallback onToggleVisibility;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onEdit,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          item.title.isEmpty ? 'Tanpa judul' : item.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          DateFormat.yMMMd('id_ID')
                              .add_jm()
                              .format(item.updatedAt),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: onToggleVisibility,
                    icon: Icon(
                      isVisible ? Icons.visibility_off : Icons.visibility,
                    ),
                  ),
                  IconButton(
                    onPressed: onCopy,
                    icon: const Icon(Icons.copy),
                    tooltip: 'Salin password',
                  ),
                  IconButton(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline),
                    color: theme.colorScheme.error,
                    tooltip: 'Hapus',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                item.username,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              SelectableText(
                isVisible
                    ? item.password
                    : '•' *
                          (item.password.isNotEmpty ? item.password.length : 8),
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 14,
                  color: isVisible
                      ? theme.colorScheme.onSurface
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (item.url.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    item.url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              if (item.notes.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  item.notes,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}


class _GridItemTile extends StatelessWidget {
  const _GridItemTile({
    required this.item,
    required this.isVisible,
    required this.onTap,
    required this.onDelete,
    required this.onToggle,
    required this.onCopy,
  });

  final VaultItem item;
  final bool isVisible;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback onToggle;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(Icons.vpn_key, size: 24, color: theme.colorScheme.primary),
                  const SizedBox(height: 4),
                  Text(
                    item.title.isEmpty ? 'Tanpa judul' : item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (item.username.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      item.username,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const Spacer(),
                  SelectableText(
                    isVisible
                        ? item.password
                        : '•' *
                              (item.password.isNotEmpty ? item.password.length : 4),
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10,
                      color: isVisible
                          ? theme.colorScheme.onSurface
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        IconButton(
                          icon: Icon(
                            isVisible ? Icons.visibility_off : Icons.visibility,
                            size: 16,
                          ),
                          onPressed: onToggle,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy, size: 16),
                          onPressed: onCopy,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 16),
                          color: theme.colorScheme.error,
                          onPressed: onDelete,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

