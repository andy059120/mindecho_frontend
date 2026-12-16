import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mindecho_flutter/core/network/api_client.dart';
import 'package:mindecho_flutter/core/storage/account_store.dart';
import 'package:mindecho_flutter/features/auth/auth_controller.dart';

import '../support.dart';

void main() {
  late MemoryStore store;
  late AuthController auth;
  late Future<http.Response> Function(http.Request) respond;
  late List<http.Request> requests;
  late bool cleaned;

  setUp(() async {
    store = MemoryStore()
      ..email = 'a@example.com'
      ..value = jsonEncode({
        'token': 'old',
        'userData': {'userId': 'a', 'id': 'internal'},
      });
    requests = [];
    cleaned = false;
    respond = (_) async => http.Response('', 204);
    auth = AuthController(
      ApiClient(
        client: MockClient((request) async {
          requests.add(request);
          return respond(request);
        }),
      ),
      store,
    );
    await auth.restore();
  });

  Future<void> remove({String id = 'a', String password = ' test '}) =>
      auth.deleteAccount(
        accountId: id,
        password: password,
        clearLocalData: () async {
          cleaned = true;
        },
      );

  test('刪除只送目前密碼，等待 204 才清除帳號、session 與記住的信箱', () async {
    final response = Completer<http.Response>();
    respond = (_) => response.future;
    final pending = remove();
    await expectLater(remove(), throwsA(isA<ApiException>()));
    expect(cleaned, isFalse);
    expect(store.value, isNotNull);
    expect(store.email, isNotNull);
    response.complete(http.Response('', 204));
    await pending;
    final request = requests.single;
    expect(request.url.path, '/api/user/account');
    expect(request.method, 'DELETE');
    expect(request.headers['Authorization'], 'Bearer old');
    expect(jsonDecode(request.body), {'password': ' test '});
    expect(cleaned, isTrue);
    expect(store.value, isNull);
    expect(store.email, isNull);
    expect(auth.session, isNull);
    expect(auth.takeWelcomeNotice()?.title, '您的帳號已成功刪除');
    expect(auth.takeWelcomeNotice(), isNull);
  });

  test('空密碼或帳號不符時不送出請求', () async {
    await expectLater(remove(password: ''), throwsA(isA<ApiException>()));
    await expectLater(remove(id: 'b'), throwsA(isA<ApiException>()));
    expect(requests, isEmpty);
    expect(cleaned, isFalse);
  });

  for (final (status, reason, message) in [
    (400, 'Password is required.', '請輸入目前密碼'),
    (403, 'Incorrect password.', '目前密碼不正確'),
    (
      403,
      'This account cannot be self-deleted. Please contact an administrator.',
      '請聯絡管理員',
    ),
    (404, 'User not found.', '找不到此帳號'),
    (429, 'Too many attempts.', '嘗試次數過多'),
    (500, 'error', '無法確認'),
    (200, 'unexpected', '無法確認'),
    (0, 'offline', '無法連線'),
  ]) {
    test('刪除未確認時保留登入與資料，顯示 $message ($status)', () async {
      respond = (_) async {
        if (status == 0) throw http.ClientException(reason);
        return http.Response(jsonEncode({'message': reason}), status);
      };
      await expectLater(
        remove(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains(message),
          ),
        ),
      );
      expect(auth.session?.token, 'old');
      expect(store.value, isNotNull);
      expect(store.email, 'a@example.com');
      expect(cleaned, isFalse);
      expect(auth.takeWelcomeNotice(), isNull);
      expect(requests, hasLength(1));
    });
  }

  test('401 只清除登入狀態，保留草稿與信箱，不重送刪除', () async {
    respond = (_) async => http.Response('', 401);
    await remove();
    expect(auth.session, isNull);
    expect(store.value, isNull);
    expect(store.email, isNotNull);
    expect(cleaned, isFalse);
    expect(requests, hasLength(1));
    expect(auth.takeWelcomeNotice()?.title, '登入已失效');
  });

  test('本機檔案清除失敗仍登出並提示，不會重送', () async {
    await auth.deleteAccount(
      accountId: 'a',
      password: 'test',
      clearLocalData: () async => throw StateError('failed'),
    );
    expect(auth.session, isNull);
    expect(store.value, isNull);
    expect(store.email, isNull);
    expect(auth.takeWelcomeNotice()?.detail, contains('未能清除'));
    expect(requests, hasLength(1));
  });

  test('舊帳號延遲收到 204 不會清除新帳號的登入資訊', () async {
    final response = Completer<http.Response>();
    respond = (request) async {
      if (request.method == 'DELETE') return response.future;
      return http.Response(
        jsonEncode({
          'token': 'new',
          'user': {'id': 'b'},
        }),
        200,
      );
    };
    final pending = remove();
    await auth.login('b@example.com', 'test', remember: true);
    response.complete(http.Response('', 204));
    await pending;
    expect(auth.session?.accountId, 'b');
    expect(store.email, 'b@example.com');
    expect(jsonDecode(store.value!)['token'], 'new');
    expect(cleaned, isTrue);
    expect(auth.takeWelcomeNotice(), isNull);
  });

  test('清除帳號下的所有草稿、媒體與未完成寫入，不影響其他帳號', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final first = KeychainAccountStore('abc');
    final second = KeychainAccountStore('abcdef');
    const keys = [
      'diary.draft.2026-11-03',
      'avatar',
      'treasure.v1',
      'media.image.jpg',
    ];
    for (final key in keys) {
      await first.write(key, 'a');
      await second.write(key, 'b');
    }
    final writing = first.write('diary.draft.2026-11-04', 'new');
    await first.clear();
    await writing;
    expect(await first.read('diary.draft.2026-11-04'), isNull);
    for (final key in keys) {
      expect(await first.read(key), isNull);
      expect(await second.read(key), 'b');
    }
  });
}
