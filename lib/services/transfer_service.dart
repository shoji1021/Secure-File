import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/transfer_request.dart';
import '../services/encryption_service.dart';

/// Firebase未使用のP2Pファイル転送サービス（Hiveベース）
/// 実際の運用ではFirebase Firestoreに置き換え可能
class TransferService {
  static TransferService? _instance;
  static TransferService get instance => _instance ??= TransferService._();
  TransferService._();

  static const String _inboxBoxName = 'transfer_inbox';
  static const String _outboxBoxName = 'transfer_outbox';

  Box<dynamic>? _inboxBox;
  Box<dynamic>? _outboxBox;

  Future<void> initialize() async {
    _inboxBox = await Hive.openBox(_inboxBoxName);
    _outboxBox = await Hive.openBox(_outboxBoxName);
  }

  /// ファイルを送信（暗号化してローカルに保存）
  Future<String> sendFile({
    required String toUserId,
    required String fileName,
    required String mimeType,
    required Uint8List fileData,
    required String senderPassword,
  }) async {
    final transferKey = EncryptionService.instance.generateTransferKey();
    final encryptedData = EncryptionService.instance
        .encryptBytes(fileData, transferKey);

    final transferId = _generateTransferId();
    final request = TransferRequest(
      id: transferId,
      fromUserId: 'SELF',
      toUserId: toUserId,
      fileName: fileName,
      mimeType: mimeType,
      encryptedData: base64.encode(encryptedData),
      transferKey: transferKey,
      createdAt: DateTime.now(),
      status: TransferStatus.pending,
    );

    await _outboxBox!.put(transferId, json.encode(request.toMap()));

    if (kDebugMode) {
      debugPrint('Transfer queued: $transferId → $toUserId');
    }
    return transferId;
  }

  /// 受信ファイル一覧を取得
  List<TransferRequest> getInbox() {
    if (_inboxBox == null) return [];
    final List<TransferRequest> items = [];
    for (final key in _inboxBox!.keys) {
      final data = _inboxBox!.get(key);
      if (data != null) {
        try {
          final map = Map<String, dynamic>.from(json.decode(data as String));
          items.add(TransferRequest.fromMap(map));
        } catch (e) {
          if (kDebugMode) debugPrint('Error reading transfer: $e');
        }
      }
    }
    items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  /// 送信済みファイル一覧
  List<TransferRequest> getOutbox() {
    if (_outboxBox == null) return [];
    final List<TransferRequest> items = [];
    for (final key in _outboxBox!.keys) {
      final data = _outboxBox!.get(key);
      if (data != null) {
        try {
          final map = Map<String, dynamic>.from(json.decode(data as String));
          items.add(TransferRequest.fromMap(map));
        } catch (e) {
          if (kDebugMode) debugPrint('Error reading transfer: $e');
        }
      }
    }
    return items;
  }

  /// 転送ファイルを受諾してVaultに保存
  Future<Uint8List> acceptTransfer(String transferId) async {
    final data = _inboxBox!.get(transferId) as String?;
    if (data == null) throw Exception('Transfer not found');
    final map = Map<String, dynamic>.from(json.decode(data));
    final request = TransferRequest.fromMap(map);
    final encryptedBytes = base64.decode(request.encryptedData);
    final decrypted = EncryptionService.instance
        .decryptBytes(encryptedBytes, request.transferKey);

    // ステータス更新
    final updated = request.copyWith(status: TransferStatus.accepted);
    await _inboxBox!.put(transferId, json.encode(updated.toMap()));

    return decrypted;
  }

  /// デモ用：受信シミュレーション
  Future<void> simulateReceive({
    required String fromUserId,
    required String fileName,
    required String mimeType,
    required Uint8List fileData,
  }) async {
    final transferKey = EncryptionService.instance.generateTransferKey();
    final encryptedData = EncryptionService.instance
        .encryptBytes(fileData, transferKey);
    final transferId = _generateTransferId();
    final request = TransferRequest(
      id: transferId,
      fromUserId: fromUserId,
      toUserId: 'SELF',
      fileName: fileName,
      mimeType: mimeType,
      encryptedData: base64.encode(encryptedData),
      transferKey: transferKey,
      createdAt: DateTime.now(),
      status: TransferStatus.pending,
    );
    await _inboxBox!.put(transferId, json.encode(request.toMap()));
  }

  String _generateTransferId() {
    final random = Random.secure();
    final bytes = List.generate(8, (_) => random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
