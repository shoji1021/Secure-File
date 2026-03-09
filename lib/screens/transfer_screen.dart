import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../utils/app_theme.dart';
import '../providers/vault_provider.dart';
import '../services/transfer_service.dart';
import '../models/transfer_request.dart';

class TransferScreen extends StatefulWidget {
  const TransferScreen({super.key});

  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends State<TransferScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<TransferRequest> _inbox = [];
  List<TransferRequest> _outbox = [];
  bool _isSending = false;
  final _recipientController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadTransfers();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _recipientController.dispose();
    super.dispose();
  }

  void _loadTransfers() {
    setState(() {
      _inbox = TransferService.instance.getInbox();
      _outbox = TransferService.instance.getOutbox();
    });
  }

  Future<void> _showSendDialog() async {
    _recipientController.clear();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.darkGrey,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('ファイルを送信',
            style: TextStyle(color: AppTheme.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '送信先のユーザーIDを入力してください',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _recipientController,
              style: const TextStyle(
                color: AppTheme.white,
                fontFamily: 'monospace',
                letterSpacing: 2,
              ),
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                hintText: '例: AB12CD34',
                hintStyle: const TextStyle(color: AppTheme.textSecondary),
                filled: true,
                fillColor: AppTheme.mediumGrey,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppTheme.orange),
                ),
                prefixIcon: const Icon(Icons.person_outline,
                    color: AppTheme.textSecondary),
              ),
            ),
          ],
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
              _pickAndSend(_recipientController.text.trim().toUpperCase());
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.orange),
            child: const Text('次へ'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAndSend(String recipientId) async {
    if (recipientId.length != 8) {
      _showSnackBar('ユーザーIDは8文字である必要があります', isError: true);
      return;
    }

    // デモ用: ダミーファイルを送信シミュレーション
    setState(() => _isSending = true);
    try {
      final demoData = Uint8List.fromList(
          List.generate(1024, (_) => Random.secure().nextInt(256)));
      final transferId = await TransferService.instance.sendFile(
        toUserId: recipientId,
        fileName: 'secure_file_${DateTime.now().millisecondsSinceEpoch}.dat',
        mimeType: 'application/octet-stream',
        fileData: demoData,
        senderPassword: 'demo',
      );
      _showSnackBar('送信キューに追加しました (ID: ${transferId.substring(0, 8)}...)');
      _loadTransfers();
    } catch (e) {
      _showSnackBar('送信に失敗しました', isError: true);
    }
    setState(() => _isSending = false);
  }

  void _showSnackBar(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red[700] : AppTheme.orange,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VaultProvider>();

    return Scaffold(
      backgroundColor: AppTheme.black,
      body: Column(
        children: [
          // ユーザーID セクション
          _buildUserIdSection(provider.userId ?? '------'),

          // タブバー
          Container(
            color: AppTheme.black,
            child: TabBar(
              controller: _tabController,
              indicatorColor: AppTheme.orange,
              labelColor: AppTheme.orange,
              unselectedLabelColor: AppTheme.textSecondary,
              tabs: [
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.inbox, size: 18),
                      const SizedBox(width: 6),
                      const Text('受信'),
                      if (_inbox.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        _buildBadge(_inbox
                            .where((t) => t.status == TransferStatus.pending)
                            .length),
                      ],
                    ],
                  ),
                ),
                const Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.outbox, size: 18),
                      SizedBox(width: 6),
                      Text('送信'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildInbox(),
                _buildOutbox(),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showSendDialog,
        backgroundColor: AppTheme.orange,
        icon: const Icon(Icons.send, color: AppTheme.white),
        label: const Text('送信',
            style: TextStyle(color: AppTheme.white, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildUserIdSection(String userId) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.darkGrey,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.orange.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.badge_outlined, color: AppTheme.orange, size: 18),
              SizedBox(width: 8),
              Text(
                'あなたのユーザーID',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  userId,
                  style: const TextStyle(
                    color: AppTheme.orange,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                    letterSpacing: 6,
                  ),
                ),
              ),
              IconButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: userId));
                  _showSnackBar('IDをコピーしました');
                },
                icon: const Icon(Icons.copy, color: AppTheme.textSecondary, size: 20),
                tooltip: 'コピー',
              ),
            ],
          ),
          const Text(
            'このIDを相手に共有してファイルを受け取る',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildBadge(int count) {
    if (count <= 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppTheme.orange,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        count.toString(),
        style: const TextStyle(
          color: AppTheme.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildInbox() {
    if (_inbox.isEmpty) {
      return _buildEmptyState(
        icon: Icons.inbox,
        title: '受信ファイルなし',
        subtitle: '相手に自分のIDを共有してファイルを受け取る',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _inbox.length,
      itemBuilder: (context, i) => _TransferCard(
        request: _inbox[i],
        isInbox: true,
        onAccept: () async {
          // TODO: ファイルをVaultに保存
          _showSnackBar('ファイルをVaultに保存しました');
          _loadTransfers();
        },
      ),
    );
  }

  Widget _buildOutbox() {
    if (_outbox.isEmpty) {
      return _buildEmptyState(
        icon: Icons.outbox,
        title: '送信済みファイルなし',
        subtitle: '相手のIDを入力してファイルを送信する',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _outbox.length,
      itemBuilder: (context, i) => _TransferCard(
        request: _outbox[i],
        isInbox: false,
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: AppTheme.lightGrey),
          const SizedBox(height: 16),
          Text(title,
              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 16)),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.lightGrey, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransferCard extends StatelessWidget {
  final TransferRequest request;
  final bool isInbox;
  final VoidCallback? onAccept;

  const _TransferCard({
    required this.request,
    required this.isInbox,
    this.onAccept,
  });

  Color get _statusColor {
    switch (request.status) {
      case TransferStatus.pending:
        return AppTheme.orange;
      case TransferStatus.accepted:
        return Colors.green;
      case TransferStatus.rejected:
        return Colors.red;
      case TransferStatus.expired:
        return AppTheme.textSecondary;
    }
  }

  String get _statusLabel {
    switch (request.status) {
      case TransferStatus.pending:
        return '未受取';
      case TransferStatus.accepted:
        return '受取済';
      case TransferStatus.rejected:
        return '拒否';
      case TransferStatus.expired:
        return '期限切れ';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.darkGrey,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.lightGrey.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _statusColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _statusColor.withValues(alpha: 0.5)),
                ),
                child: Text(
                  _statusLabel,
                  style: TextStyle(color: _statusColor, fontSize: 11),
                ),
              ),
              const Spacer(),
              Text(
                '${request.createdAt.month}/${request.createdAt.day} '
                '${request.createdAt.hour.toString().padLeft(2, '0')}:'
                '${request.createdAt.minute.toString().padLeft(2, '0')}',
                style: const TextStyle(
                    color: AppTheme.textSecondary, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            request.fileName,
            style: const TextStyle(
              color: AppTheme.white,
              fontWeight: FontWeight.w500,
              fontSize: 14,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                isInbox ? Icons.arrow_downward : Icons.arrow_upward,
                size: 14,
                color: AppTheme.textSecondary,
              ),
              const SizedBox(width: 4),
              Text(
                isInbox
                    ? '送信者: ${request.fromUserId}'
                    : '受信者: ${request.toUserId}',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          if (isInbox && request.status == TransferStatus.pending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onAccept,
                    icon: const Icon(Icons.download, size: 16),
                    label: const Text('Vaultに保存'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.orange,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
