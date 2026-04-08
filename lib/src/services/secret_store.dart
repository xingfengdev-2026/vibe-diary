import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SyncSecrets {
  const SyncSecrets({
    required this.serverPassword,
    required this.passphrase,
  });

  final String serverPassword;
  final String passphrase;

  bool get isComplete =>
      serverPassword.trim().isNotEmpty && passphrase.trim().isNotEmpty;
}

abstract class SecretStore {
  Future<SyncSecrets?> loadSecrets();

  Future<void> saveSecrets({
    String? serverPassword,
    String? passphrase,
  });

  Future<void> savePassphrase(String passphrase);

  Future<void> clear();
}

class SecureSecretStore implements SecretStore {
  SecureSecretStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _serverPasswordKey = 'sync_server_password';
  static const _passphraseKey = 'sync_psk';

  final FlutterSecureStorage _storage;

  @override
  Future<SyncSecrets?> loadSecrets() async {
    final serverPassword = await _storage.read(key: _serverPasswordKey);
    final passphrase = await _storage.read(key: _passphraseKey);
    if (serverPassword == null || passphrase == null) {
      return null;
    }
    return SyncSecrets(
      serverPassword: serverPassword,
      passphrase: passphrase,
    );
  }

  @override
  Future<void> saveSecrets({
    String? serverPassword,
    String? passphrase,
  }) async {
    if (serverPassword != null) {
      await _storage.write(key: _serverPasswordKey, value: serverPassword);
    }
    if (passphrase != null) {
      await _storage.write(key: _passphraseKey, value: passphrase);
    }
  }

  @override
  Future<void> savePassphrase(String passphrase) async {
    await _storage.write(key: _passphraseKey, value: passphrase);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _serverPasswordKey);
    await _storage.delete(key: _passphraseKey);
  }
}
