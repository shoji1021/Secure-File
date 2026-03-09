import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import '../utils/app_theme.dart';
import '../providers/vault_provider.dart';
import '../models/vault_file.dart';
import 'transfer_screen.dart';

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _showUserId = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<VaultProvider>().refreshFiles();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _pickAndAddFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      if (file.bytes == null) return;

      final mimeType = _getMimeType(file.name);
      if (!mounted) return;
      await context.read<VaultProvider>().addFile(
        fileName: file.name,
        mimeType: mimeType,
        fileData: file.bytes!,
      );
      if (!mounted) return;
      _showSnackBar('「${file.name}」を暗号化保存しました');
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('ファイルの読み込みに失敗しました', isError: true);
    }
  }

  String _getMimeType(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    const mimeMap = {
      'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png',
      'gif': 'image/gif', 'webp': 'image/webp', 'mp4': 'video/mp4',
      'mov': 'video/quicktime', 'mp3': 'audio/mpeg', 'wav': 'audio/wav',
      'pdf': 'application/pdf', 'txt': 'text/plain',
      'zip': 'application/zip', 'doc': 'application/msword',
    };
    return mimeMap[ext] ?? 'application/octet-stream';
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red[700] : AppTheme.orange,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _confirmLock() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.darkGrey,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Vaultをロック', style: TextStyle(color: AppTheme.white)),
        content: const Text(
          '電卓画面に戻ります。\n再度アクセスするにはパスワードが必要です。',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('キャンセル',
                style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.read<VaultProvider>().lock();
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.orange),
            child: const Text('ロック'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<VaultProvider>(
      builder: (context, provider, _) {
        return Scaffold(
          backgroundColor: AppTheme.black,
          appBar: AppBar(
            backgroundColor: AppTheme.black,
            title: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppTheme.orange,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'CALC VAULT',
                  style: TextStyle(
                    color: AppTheme.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 3,
                  ),
                ),
              ],
            ),
            actions: [
              // ユーザーID表示
              GestureDetector(
                onTap: () => setState(() => _showUserId = !_showUserId),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppTheme.orange.withValues(alpha: 0.5)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _showUserId
                        ? (provider.userId ?? '------')
                        : '••••••••',
                    style: const TextStyle(
                      color: AppTheme.orange,
                      fontSize: 11,
                      fontFamily: 'monospace',
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ),
              // ロックボタン
              IconButton(
                icon: const Icon(Icons.lock_outline, color: AppTheme.white),
                onPressed: _confirmLock,
                tooltip: 'ロック',
              ),
            ],
            bottom: TabBar(
              controller: _tabController,
              indicatorColor: AppTheme.orange,
              labelColor: AppTheme.orange,
              unselectedLabelColor: AppTheme.textSecondary,
              tabs: const [
                Tab(icon: Icon(Icons.folder_outlined), text: 'ファイル'),
                Tab(icon: Icon(Icons.swap_horiz), text: '転送'),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            children: [
              _FilesTab(
                files: provider.files,
                isLoading: provider.isLoading,
                onPickFile: _pickAndAddFile,
                onDeleteFile: (id) => provider.deleteFile(id),
                onRefresh: () => provider.refreshFiles(),
              ),
              const TransferScreen(),
            ],
          ),
          floatingActionButton: _tabController.index == 0
              ? FloatingActionButton(
                  onPressed: _pickAndAddFile,
                  backgroundColor: AppTheme.orange,
                  child: const Icon(Icons.add, color: AppTheme.white),
                )
              : null,
        );
      },
    );
  }
}

// ファイルタブ
class _FilesTab extends StatelessWidget {
  final List<VaultFile> files;
  final bool isLoading;
  final VoidCallback onPickFile;
  final Function(String) onDeleteFile;
  final VoidCallback onRefresh;

  const _FilesTab({
    required this.files,
    required this.isLoading,
    required this.onPickFile,
    required this.onDeleteFile,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.orange),
      );
    }

    if (files.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.shield_outlined,
              size: 72,
              color: AppTheme.orange.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            const Text(
              'ファイルがありません',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '+ ボタンでファイルを追加',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: onPickFile,
              icon: const Icon(Icons.add),
              label: const Text('ファイルを追加'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.orange,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      color: AppTheme.orange,
      backgroundColor: AppTheme.darkGrey,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: files.length,
        itemBuilder: (context, index) {
          final file = files[index];
          return _FileCard(
            file: file,
            onDelete: () => onDeleteFile(file.id),
          );
        },
      ),
    );
  }
}

class _FileCard extends StatelessWidget {
  final VaultFile file;
  final VoidCallback onDelete;

  const _FileCard({required this.file, required this.onDelete});

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.darkGrey,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('ファイルを削除',
            style: TextStyle(color: AppTheme.white)),
        content: Text(
          '「${file.name}」を完全に削除しますか？\nこの操作は元に戻せません。',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('キャンセル',
                style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              onDelete();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red[700]),
            child: const Text('削除'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppTheme.darkGrey,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.lightGrey.withValues(alpha: 0.5),
          width: 0.5,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppTheme.orange.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: AppTheme.orange.withValues(alpha: 0.3),
            ),
          ),
          child: Center(
            child: Text(
              file.fileTypeIcon,
              style: const TextStyle(fontSize: 22),
            ),
          ),
        ),
        title: Text(
          file.name,
          style: const TextStyle(
            color: AppTheme.white,
            fontWeight: FontWeight.w500,
            fontSize: 14,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            children: [
              Text(
                file.formattedSize,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lock, size: 10, color: Colors.green),
                    SizedBox(width: 2),
                    Text(
                      'AES-256',
                      style: TextStyle(color: Colors.green, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        trailing: PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, color: AppTheme.textSecondary),
          color: AppTheme.mediumGrey,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          onSelected: (value) async {
            if (value == 'delete') _confirmDelete(context);
            if (value == 'info') _showFileInfo(context);
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'info',
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: AppTheme.white, size: 18),
                  SizedBox(width: 8),
                  Text('詳細情報', style: TextStyle(color: AppTheme.white)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete_outline, color: Colors.red[400], size: 18),
                  const SizedBox(width: 8),
                  Text('削除', style: TextStyle(color: Colors.red[400])),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showFileInfo(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.darkGrey,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('ファイル詳細',
            style: TextStyle(color: AppTheme.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _InfoRow('ファイル名', file.name),
            _InfoRow('種類', file.mimeType),
            _InfoRow('元サイズ', file.formattedSize),
            _InfoRow('作成日時',
                '${file.createdAt.year}/${file.createdAt.month.toString().padLeft(2, '0')}/${file.createdAt.day.toString().padLeft(2, '0')}'),
            _InfoRow('暗号化', 'AES-256-CBC'),
            _InfoRow('ID', file.id.substring(0, 16) + '...'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('閉じる',
                style: TextStyle(color: AppTheme.orange)),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppTheme.white,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
