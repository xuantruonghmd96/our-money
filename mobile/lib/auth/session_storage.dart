import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../data/database.dart';
import 'session_api.dart';

class SavedSession {
  const SavedSession({
    required this.accountId,
    required this.email,
    required this.origin,
    this.refreshToken,
    this.wiping = false,
  });

  factory SavedSession.decode(String value) {
    final json = jsonDecode(value) as Map<String, Object?>;
    final accountId = json['accountId'] as String;
    final token = json['refreshToken'] as String?;
    if (!MoneyDatabase.isUuidV7(accountId) ||
        (token != null && !SessionApi.validRefreshToken(token))) {
      throw const FormatException('Invalid saved session.');
    }
    return SavedSession(
      accountId: accountId,
      email: json['email'] as String,
      origin: json['origin'] as String,
      refreshToken: token,
      wiping: json['wiping'] as bool,
    );
  }

  final String accountId;
  final String email;
  final String origin;
  final String? refreshToken;
  final bool wiping;

  SavedSession withoutToken({bool wiping = false}) => SavedSession(
    accountId: accountId,
    email: email,
    origin: origin,
    wiping: wiping,
  );

  String encode() => jsonEncode({
    'accountId': accountId,
    'email': email,
    'origin': origin,
    'refreshToken': refreshToken,
    'wiping': wiping,
  });
}

abstract interface class SessionStorage {
  Future<SavedSession?> read();
  Future<void> write(SavedSession session);
  Future<void> clear();
}

class KeystoreSessionStorage implements SessionStorage {
  const KeystoreSessionStorage();

  static const _key = 'our_money_session';
  static const _platform = MethodChannel('our_money/app');
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false, storageNamespace: _key),
  );

  @override
  Future<SavedSession?> read() async {
    final value = await _storage.read(key: _key);
    return value == null ? null : SavedSession.decode(value);
  }

  @override
  Future<void> write(SavedSession session) async {
    await _storage.write(key: _key, value: session.encode());
    await _platform.invokeMethod<void>('commitSessionStorage');
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _key);
    await _platform.invokeMethod<void>('commitSessionStorage');
  }
}
