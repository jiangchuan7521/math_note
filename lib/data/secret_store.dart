import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// API Key 等敏感信息的存储抽象。
abstract class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// 基于系统安全存储（Android Keystore / iOS Keychain）。
///
/// 读写异常一律降级为「无值 / 忽略」：个别机型的安全存储可能不可用，
/// 不能因此让设置页或识图流程崩溃。
class SecureSecretStore implements SecretStore {
  SecureSecretStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } catch (_) {
      // 忽略：极端情况下写入失败不阻断主流程。
    }
  }

  @override
  Future<void> delete(String key) async {
    try {
      await _storage.delete(key: key);
    } catch (_) {
      // 忽略。
    }
  }
}

/// 内存实现：仅用于单元测试与无设备预览。
class MemorySecretStore implements SecretStore {
  final Map<String, String> _data = {};

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async {
    _data[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _data.remove(key);
  }
}
