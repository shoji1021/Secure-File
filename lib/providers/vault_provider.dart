import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../services/auth_service.dart';
import '../services/storage_service.dart';
import '../models/vault_file.dart';

enum AppState { calculator, vault }

class VaultProvider extends ChangeNotifier {
  AppState _appState = AppState.calculator;
  bool _isLoading = false;
  String? _errorMessage;
  List<VaultFile> _files = [];
  String? _userId;
  int _failedAttempts = 0;
  bool _isLocked = false;

  AppState get appState => _appState;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<VaultFile> get files => _files;
  String? get userId => _userId;
  bool get isLocked => _isLocked;
  int get failedAttempts => _failedAttempts;

  Future<void> initialize() async {
    _userId = await StorageService.instance.getUserId();
    await AuthService.instance.initialize();
    notifyListeners();
  }

  /// パスワードを検証してVaultを解錠
  Future<bool> unlock(String password) async {
    if (_isLocked) return false;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await AuthService.instance.verifyAdminPassword(password);
      if (result.success) {
        await AuthService.instance.startSession(password);
        _appState = AppState.vault;
        _failedAttempts = 0;
        await _loadFiles();
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _failedAttempts++;
        if (_failedAttempts >= 5) {
          _isLocked = true;
          _errorMessage = '認証失敗が多すぎます。30秒後に再試行してください。';
          Future.delayed(const Duration(seconds: 30), () {
            _isLocked = false;
            _failedAttempts = 0;
            notifyListeners();
          });
        }
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = 'エラーが発生しました';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Vaultをロック
  void lock() {
    AuthService.instance.endSession();
    _appState = AppState.calculator;
    _files = [];
    notifyListeners();
  }

  Future<void> _loadFiles() async {
    _files = StorageService.instance.getFiles();
  }

  Future<void> refreshFiles() async {
    await _loadFiles();
    notifyListeners();
  }

  /// ファイルを追加
  Future<void> addFile({
    required String fileName,
    required String mimeType,
    required Uint8List fileData,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final fileId = _generateId();
      await StorageService.instance.saveFile(
        fileId: fileId,
        fileName: fileName,
        mimeType: mimeType,
        fileData: fileData,
      );
      await _loadFiles();
    } catch (e) {
      _errorMessage = 'ファイルの保存に失敗しました: $e';
      if (kDebugMode) debugPrint('Add file error: $e');
    }
    _isLoading = false;
    notifyListeners();
  }

  /// ファイルを削除
  Future<void> deleteFile(String fileId) async {
    await StorageService.instance.deleteFile(fileId);
    await _loadFiles();
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  String _generateId() {
    final random = Random.secure();
    final ts = DateTime.now().millisecondsSinceEpoch.toString();
    final suffix = List.generate(6, (_) =>
        'abcdefghijklmnopqrstuvwxyz0123456789'[random.nextInt(36)]).join();
    return '${ts}_$suffix';
  }
}
