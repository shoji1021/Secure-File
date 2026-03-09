import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/foundation.dart';

class EncryptionService {
  static EncryptionService? _instance;
  static EncryptionService get instance =>
      _instance ??= EncryptionService._();
  EncryptionService._();

  /// デバイス固有キーからAES-256キーを派生
  enc.Key _deriveKey(String masterPassword) {
    final bytes = utf8.encode(masterPassword + 'CalcVault_Salt_v1');
    final digest = sha256.convert(bytes);
    return enc.Key(Uint8List.fromList(digest.bytes));
  }

  /// データを暗号化してBase64文字列に変換
  String encrypt(String plainText, String masterPassword) {
    try {
      final key = _deriveKey(masterPassword);
      final iv = enc.IV.fromSecureRandom(16);
      final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
      final encrypted = encrypter.encrypt(plainText, iv: iv);
      // IV + encrypted data をBase64エンコード
      final combined = iv.bytes + encrypted.bytes;
      return base64Url.encode(combined);
    } catch (e) {
      if (kDebugMode) debugPrint('Encryption error: $e');
      rethrow;
    }
  }

  /// Base64文字列を復号化
  String decrypt(String cipherText, String masterPassword) {
    try {
      final key = _deriveKey(masterPassword);
      final combined = base64Url.decode(cipherText);
      final iv = enc.IV(Uint8List.fromList(combined.sublist(0, 16)));
      final cipherBytes = enc.Encrypted(
          Uint8List.fromList(combined.sublist(16)));
      final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
      return encrypter.decrypt(cipherBytes, iv: iv);
    } catch (e) {
      if (kDebugMode) debugPrint('Decryption error: $e');
      rethrow;
    }
  }

  /// バイナリデータを暗号化
  Uint8List encryptBytes(Uint8List data, String masterPassword) {
    final key = _deriveKey(masterPassword);
    final iv = enc.IV.fromSecureRandom(16);
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    final encrypted = encrypter.encryptBytes(data, iv: iv);
    final combined = Uint8List(16 + encrypted.bytes.length);
    combined.setRange(0, 16, iv.bytes);
    combined.setRange(16, combined.length, encrypted.bytes);
    return combined;
  }

  /// 暗号化バイナリデータを復号化
  Uint8List decryptBytes(Uint8List combined, String masterPassword) {
    final key = _deriveKey(masterPassword);
    final iv = enc.IV(Uint8List.fromList(combined.sublist(0, 16)));
    final cipherBytes = enc.Encrypted(
        Uint8List.fromList(combined.sublist(16)));
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    return Uint8List.fromList(encrypter.decryptBytes(cipherBytes, iv: iv));
  }

  /// パスワードのハッシュ生成（検証用）
  String hashPassword(String password) {
    final bytes = utf8.encode(password + 'CalcVault_PwHash_v1');
    return sha256.convert(bytes).toString();
  }

  /// ランダムなユーザーIDを生成（8文字英数字）
  String generateUserId() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random.secure();
    return List.generate(8, (_) => chars[random.nextInt(chars.length)]).join();
  }

  /// ファイル転送用の一時暗号化キー生成
  String generateTransferKey() {
    final random = Random.secure();
    final bytes = List.generate(32, (_) => random.nextInt(256));
    return base64Url.encode(bytes);
  }
}
