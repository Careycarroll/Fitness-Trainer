import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Well-known OS keychain keys reserved for optional BYOK AI providers (`#242`).
///
/// Secrets MUST flow exclusively through [SecureSecretStore] and never be
/// persisted in Drift SQLite, backup JSON payloads, folder sync, or logs.
abstract final class SecretKeys {
  static const String geminiApiKey = 'byok_gemini_api_key';
  static const String openAiApiKey = 'byok_openai_api_key';
  static const String anthropicApiKey = 'byok_anthropic_api_key';
  static const String ollamaAuthToken = 'byok_ollama_auth_token';

  static const List<String> allKnownKeys = <String>[
    geminiApiKey,
    openAiApiKey,
    anthropicApiKey,
    ollamaAuthToken,
  ];
}

/// Typed failure wrapper thrown by [KeychainSecretStore] without leaking values.
class SecretStoreException implements Exception {
  const SecretStoreException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() =>
      code == null ? 'SecretStoreException: $message' : 'SecretStoreException($code): $message';
}

/// Single boundary for reading/writing sensitive credentials in the OS keychain.
abstract class SecureSecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
  Future<void> deleteAll();
  Future<bool> containsKey(String key);
}

/// Production [SecureSecretStore] backed by Android Keystore / macOS Keychain.
class KeychainSecretStore implements SecureSecretStore {
  KeychainSecretStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              mOptions: MacOsOptions(
                accessibility: KeychainAccessibility.first_unlock,
              ),
            );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } on PlatformException catch (e) {
      throw SecretStoreException(
        e.message ?? 'Failed to read secret from OS keychain.',
        code: e.code,
      );
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } on PlatformException catch (e) {
      throw SecretStoreException(
        e.message ?? 'Failed to write secret to OS keychain.',
        code: e.code,
      );
    }
  }

  @override
  Future<void> delete(String key) async {
    try {
      await _storage.delete(key: key);
    } on PlatformException catch (e) {
      throw SecretStoreException(
        e.message ?? 'Failed to delete secret from OS keychain.',
        code: e.code,
      );
    }
  }

  @override
  Future<void> deleteAll() async {
    try {
      await _storage.deleteAll();
    } on PlatformException catch (e) {
      throw SecretStoreException(
        e.message ?? 'Failed to clear OS keychain secrets.',
        code: e.code,
      );
    }
  }

  @override
  Future<bool> containsKey(String key) async {
    try {
      return await _storage.containsKey(key: key);
    } on PlatformException catch (e) {
      throw SecretStoreException(
        e.message ?? 'Failed to inspect OS keychain.',
        code: e.code,
      );
    }
  }
}

/// In-memory [SecureSecretStore] for unit/widget tests and headless runs.
class InMemorySecretStore implements SecureSecretStore {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    _values.clear();
  }

  @override
  Future<bool> containsKey(String key) async => _values.containsKey(key);
}

/// Pure regex scrubber that masks API keys, bearer tokens, and auth headers.
abstract final class SecretRedactor {
  static final List<RegExp> _patterns = <RegExp>[
    RegExp(r'AIza[0-9A-Za-z\-_]{20,}'),
    RegExp(r'sk-ant-[0-9A-Za-z\-_]{16,}'),
    RegExp(r'sk-[0-9A-Za-z\-_]{16,}'),
    RegExp(
      r'(authorization|x-api-key|api[_-]?key)\s*[:=]\s*\S+',
      caseSensitive: false,
    ),
    RegExp(r'bearer\s+[0-9A-Za-z\.\-_]+', caseSensitive: false),
  ];

  static const List<String> _secretSettingKeyTokens = <String>[
    'secret',
    'api_key',
    'apikey',
    'token',
    'password',
  ];

  /// Replaces common secret/header patterns in [text] with `[REDACTED]`.
  static String redact(String text) {
    var result = text;
    for (final pattern in _patterns) {
      result = result.replaceAll(pattern, '[REDACTED]');
    }
    return result;
  }

  /// True when a `user_settings` key name looks like credential material.
  static bool isSecretSettingKey(String key) {
    final lower = key.toLowerCase();
    for (final token in _secretSettingKeyTokens) {
      if (lower.contains(token)) return true;
    }
    return false;
  }
}
