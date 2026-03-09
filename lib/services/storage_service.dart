import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../models/vault_file.dart';
import 'encryption_service.dart';

class StorageService {
  static StorageService? _instance;
  static StorageService get instance => _instance ??= StorageService._();
  StorageService._();

  static const String _filesBoxName = 'vault_files';
  static const String _metaBoxName = 'vault_meta';
  static const String _encryptedDirName = '.calcvault_enc';

  Box<dynamic>? _filesBox;
  Box<dynamic>? _metaBox;
  String? _masterPassword;
  String? _vaultPath;

  Future<void> initialize() async {
    await Hive.initFlutter();
    _filesBox = await Hive.openBox(_filesBoxName);
    _metaBox = await Hive.openBox(_metaBoxName);

    if (!kIsWeb) {
      final appDir = await getApplicationSupportDirectory();
      _vaultPath = p.join(appDir.path, _encryptedDirName);
      await Directory(_vaultPath!).create(recursive: true);
    }
  }

  void setMasterPassword(String password) {
    _masterPassword = password;
  }

  void clearMasterPassword() {
    _masterPassword = null;
  }

  bool get isUnlocked => _masterPassword != null;

  /// ファイルメタデータ一覧を取得
  List<VaultFile> getFiles() {
    if (_filesBox == null) return [];
    final List<VaultFile> files = [];
    for (final key in _filesBox!.keys) {
      final data = _filesBox!.get(key);
      if (data != null) {
        try {
          final map = Map<String, dynamic>.from(json.decode(data as String));
          files.add(VaultFile.fromMap(map));
        } catch (e) {
          if (kDebugMode) debugPrint('Error reading file: $e');
        }
      }
    }
    files.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return files;
  }

  /// ファイルを暗号化して保存
  Future<void> saveFile({
    required String fileId,
    required String fileName,
    required String mimeType,
    required Uint8List fileData,
    String? folderId,
  }) async {
    if (_masterPassword == null) throw Exception('Vault is locked');
    final enc = EncryptionService.instance;
    final encryptedData = enc.encryptBytes(fileData, _masterPassword!);
    final file = VaultFile(
      id: fileId,
      name: fileName,
      mimeType: mimeType,
      size: fileData.length,
      encryptedSize: encryptedData.length,
      createdAt: DateTime.now(),
      folderId: folderId,
    );

    // メタデータ保存
    await _filesBox!.put(fileId, json.encode(file.toMap()));

    // 暗号化データ保存
    if (kIsWeb) {
      // Web: Hiveにbase64で保存
      await _metaBox!.put('data_$fileId', base64.encode(encryptedData));
    } else {
      // Mobile/Desktop: ファイルシステムに保存
      final filePath = p.join(_vaultPath!, '$fileId.enc');
      await File(filePath).writeAsBytes(encryptedData);
    }
  }

  /// ファイルを復号化して読み込み
  Future<Uint8List> readFile(String fileId) async {
    if (_masterPassword == null) throw Exception('Vault is locked');
    Uint8List encryptedData;
    if (kIsWeb) {
      final encoded = _metaBox!.get('data_$fileId') as String?;
      if (encoded == null) throw Exception('File not found');
      encryptedData = base64.decode(encoded);
    } else {
      final filePath = p.join(_vaultPath!, '$fileId.enc');
      encryptedData = await File(filePath).readAsBytes();
    }
    return EncryptionService.instance.decryptBytes(encryptedData, _masterPassword!);
  }

  /// ファイルを削除
  Future<void> deleteFile(String fileId) async {
    await _filesBox!.delete(fileId);
    if (kIsWeb) {
      await _metaBox!.delete('data_$fileId');
    } else {
      final filePath = p.join(_vaultPath!, '$fileId.enc');
      final file = File(filePath);
      if (await file.exists()) await file.delete();
    }
  }

  /// ユーザーIDを取得または生成
  Future<String> getUserId() async {
    String? userId = _metaBox!.get('user_id') as String?;
    if (userId == null) {
      userId = EncryptionService.instance.generateUserId();
      await _metaBox!.put('user_id', userId);
    }
    return userId;
  }

  /// ローカルパスワードハッシュを保存
  Future<void> saveLocalPasswordHash(String hash) async {
    await _metaBox!.put('local_pw_hash', hash);
  }

  /// ローカルパスワードハッシュを取得
  String? getLocalPasswordHash() {
    return _metaBox!.get('local_pw_hash') as String?;
  }

  /// セットアップ済みかどうか
  bool get isSetup {
    return _metaBox?.get('user_id') != null;
  }
}
