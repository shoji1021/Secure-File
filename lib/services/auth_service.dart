import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/encryption_service.dart';
import '../services/storage_service.dart';

/// Firebaseを使わないスタンドアロン認証サービス
/// Firebase未設定時はローカルパスワードのみで動作
class AuthService {
  static AuthService? _instance;
  static AuthService get instance => _instance ??= AuthService._();
  AuthService._();

  // デフォルトの管理者パスワード（Firebase未設定時）
  static const String _defaultAdminPassword = '1337=';
  static const String _prefKeyLocalPw = 'calc_vault_local_pw_hash';
  static const String _prefKeyUserId = 'calc_vault_user_id';

  bool _isAuthenticated = false;
  String? _currentUserId;

  bool get isAuthenticated => _isAuthenticated;
  String? get currentUserId => _currentUserId;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _currentUserId = prefs.getString(_prefKeyUserId);
    if (_currentUserId == null) {
      _currentUserId = EncryptionService.instance.generateUserId();
      await prefs.setString(_prefKeyUserId, _currentUserId!);
    }
  }

  /// 管理者パスワードを検証（Firebase優先、フォールバックはデフォルト）
  Future<AuthResult> verifyAdminPassword(String inputPassword) async {
    // デフォルトパスワードチェック
    if (inputPassword == _defaultAdminPassword) {
      return AuthResult(
        success: true,
        userId: _currentUserId,
        isAdmin: true,
        source: 'local_default',
      );
    }

    // ローカル保存パスワードチェック
    final prefs = await SharedPreferences.getInstance();
    final savedHash = prefs.getString(_prefKeyLocalPw);
    if (savedHash != null) {
      final inputHash = EncryptionService.instance.hashPassword(inputPassword);
      if (inputHash == savedHash) {
        return AuthResult(
          success: true,
          userId: _currentUserId,
          isAdmin: false,
          source: 'local_saved',
        );
      }
    }

    return AuthResult(success: false);
  }

  /// Firebase Firestoreからパスワードを取得して検証
  Future<AuthResult> verifyWithFirebase(String inputPassword) async {
    // Firebase未設定の場合はローカル認証にフォールバック
    return verifyAdminPassword(inputPassword);
  }

  /// 認証成功後にセッションを開始
  Future<void> startSession(String password) async {
    _isAuthenticated = true;
    StorageService.instance.setMasterPassword(password);
    if (kDebugMode) debugPrint('Session started for user: $_currentUserId');
  }

  /// セッションを終了
  void endSession() {
    _isAuthenticated = false;
    StorageService.instance.clearMasterPassword();
  }

  /// ローカルパスワードを変更
  Future<void> changeLocalPassword(String newPassword) async {
    final prefs = await SharedPreferences.getInstance();
    final hash = EncryptionService.instance.hashPassword(newPassword);
    await prefs.setString(_prefKeyLocalPw, hash);
  }

  String get userId => _currentUserId ?? 'UNKNOWN';
}

class AuthResult {
  final bool success;
  final String? userId;
  final bool isAdmin;
  final String? source;
  final String? error;

  AuthResult({
    required this.success,
    this.userId,
    this.isAdmin = false,
    this.source,
    this.error,
  });
}
