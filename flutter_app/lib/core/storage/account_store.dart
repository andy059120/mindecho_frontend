import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class AccountStore {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);
  Future<void> clear();
}

class KeychainAccountStore implements AccountStore {
  KeychainAccountStore(String accountId)
    : prefix = 'mindecho.${base64Url.encode(utf8.encode(accountId))}';
  final String prefix;
  static const _storage = FlutterSecureStorage();
  Future<void> _queue = Future.value();
  @override
  Future<String?> read(String key) async {
    await _queue;
    return _storage.read(key: '$prefix.$key');
  }

  Future<void> _enqueue(Future<void> Function() action) {
    final operation = _queue.then((_) => action());
    _queue = operation.catchError((Object _) {});
    return operation;
  }

  @override
  Future<void> write(String key, String? value) => _enqueue(
    () => value == null
        ? _storage.delete(key: '$prefix.$key')
        : _storage.write(key: '$prefix.$key', value: value),
  );

  @override
  Future<void> clear() => _enqueue(() async {
    // 草稿依日期命名，Web 媒體也可能已無索引。只清除此帳號的完整前綴。
    final keys = (await _storage.readAll()).keys
        .where((key) => key.startsWith('$prefix.'))
        .toList();
    await Future.wait(keys.map((key) => _storage.delete(key: key)));
  });
}
