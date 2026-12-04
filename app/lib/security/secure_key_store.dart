import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstract key-storage seam so production uses Android Keystore / iOS Keychain
/// via [FlutterSecureStorage] while unit tests can exercise an in-memory store.
abstract interface class SecureKeyStore {
  Future<String?> read(String namespace, String key);
  Future<void> write(String namespace, String key, String value);
  Future<void> delete(String namespace, String key);
}

class FlutterSecureKeyStore implements SecureKeyStore {
  const FlutterSecureKeyStore();

  FlutterSecureStorage _storage(String namespace) => FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false, storageNamespace: namespace),
  );

  @override
  Future<String?> read(String namespace, String key) =>
      _storage(namespace).read(key: key);

  @override
  Future<void> write(String namespace, String key, String value) =>
      _storage(namespace).write(key: key, value: value);

  @override
  Future<void> delete(String namespace, String key) =>
      _storage(namespace).delete(key: key);
}

class InMemoryKeyStore implements SecureKeyStore {
  final Map<String, String> _data = {};

  @override
  Future<String?> read(String namespace, String key) async =>
      _data['$namespace:$key'];

  @override
  Future<void> write(String namespace, String key, String value) async {
    _data['$namespace:$key'] = value;
  }

  @override
  Future<void> delete(String namespace, String key) async {
    _data.remove('$namespace:$key');
  }
}
