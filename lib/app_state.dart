import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models.dart';

class AppState extends ChangeNotifier {
  AppState._();
  static final AppState instance = AppState._();

  static const _kAccounts = 'strassemail.accounts.v1';
  static const _kActive = 'strassemail.active.v1';
  static const _kLegacyAccounts = 'pyramidmail.accounts.v1';
  static const _kLegacyActive = 'pyramidmail.active.v1';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  List<AccountConfig> accounts = [];
  String? _activeEmail;
  bool ready = false;

  AccountConfig? get active {
    for (final a in accounts) {
      if (a.email == _activeEmail) return a;
    }
    return accounts.isEmpty ? null : accounts.first;
  }

  Future<void> load() async {
    try {
      final currentRaw = await _storage.read(key: _kAccounts);
      final raw = currentRaw ?? await _storage.read(key: _kLegacyAccounts);
      if (raw != null) {
        accounts = (jsonDecode(raw) as List)
            .map((e) => AccountConfig.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        if (currentRaw == null) {
          await _storage.write(key: _kAccounts, value: raw);
        }
      }

      _activeEmail = await _storage.read(key: _kActive);
      if (_activeEmail == null) {
        _activeEmail = await _storage.read(key: _kLegacyActive);
        if (_activeEmail != null) {
          await _storage.write(key: _kActive, value: _activeEmail);
        }
      }
    } catch (_) {
      accounts = [];
    }
    ready = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    await _storage.write(
      key: _kAccounts,
      value: jsonEncode(accounts.map((a) => a.toJson()).toList()),
    );
    if (_activeEmail == null) {
      await _storage.delete(key: _kActive);
    } else {
      await _storage.write(key: _kActive, value: _activeEmail);
    }
  }

  Future<void> addAccount(AccountConfig account) async {
    accounts = [
      ...accounts.where(
        (saved) => saved.email.toLowerCase() != account.email.toLowerCase(),
      ),
      account,
    ];
    _activeEmail = account.email;
    await _persist();
    notifyListeners();
  }

  Future<void> setActive(String email) async {
    _activeEmail = email;
    await _persist();
    notifyListeners();
  }

  Future<void> updateOAuthRefreshToken(
    String email,
    String refreshToken,
  ) async {
    var changed = false;
    accounts = accounts.map((account) {
      if (account.email.toLowerCase() != email.toLowerCase()) {
        return account;
      }
      changed = true;
      return AccountConfig(
        email: account.email,
        password: account.password,
        displayName: account.displayName,
        username: account.username,
        providerId: account.providerId,
        useOAuth: account.useOAuth,
        oauthRefreshToken: refreshToken,
        imapHost: account.imapHost,
        imapPort: account.imapPort,
        imapSsl: account.imapSsl,
        smtpHost: account.smtpHost,
        smtpPort: account.smtpPort,
        smtpSsl: account.smtpSsl,
      );
    }).toList();
    if (changed) {
      await _persist();
      notifyListeners();
    }
  }

  Future<void> removeAccount(String email) async {
    accounts = accounts.where((a) => a.email != email).toList();
    if (_activeEmail == email) {
      _activeEmail = accounts.isEmpty ? null : accounts.first.email;
    }
    await _persist();
    notifyListeners();
  }
}
