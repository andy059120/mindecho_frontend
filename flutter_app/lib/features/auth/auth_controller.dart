import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/network/api_client.dart';
import '../../core/storage/session_store.dart';

enum RegistrationResult { signedIn, loginRequired, emailInUse }

class AuthSession {
  const AuthSession({
    required this.token,
    required this.user,
    required this.savedAt,
    this.refreshToken,
  });
  final String token;
  final String? refreshToken;
  final Map<String, dynamic> user;
  final DateTime savedAt;
  String get accountId =>
      (user['userId'] ?? user['id'] ?? user['email']) as String;
  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final token = json['token'] ?? json['accessToken'];
    final user = json['user'] ?? json['userData'];
    if (json['success'] == false ||
        token is! String ||
        token.isEmpty ||
        user is! Map<String, dynamic>) {
      throw const ApiException('登入回應格式異常，請重新登入');
    }
    return AuthSession(
      token: token,
      refreshToken: json['refreshToken'] as String?,
      user: user,
      savedAt:
          DateTime.tryParse(json['savedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
  Map<String, dynamic> toJson() => {
    'token': token,
    'refreshToken': refreshToken,
    'user': user,
    'savedAt': savedAt.toIso8601String(),
  };
}

class AuthController extends ChangeNotifier {
  AuthController(this.api, this.store);
  final ApiClient api;
  final SessionStore store;
  AuthSession? session;
  bool restoring = true;
  Future<void>? _refreshing;
  Future<void> _storageQueue = Future.value();
  int _generation = 0;
  bool _deleting = false;
  ({String title, String? detail})? _welcomeNotice;

  ({String title, String? detail})? takeWelcomeNotice() {
    final notice = _welcomeNotice;
    _welcomeNotice = null;
    return notice;
  }

  Future<void> _persist(Future<void> Function() operation) {
    final pending = _storageQueue.then((_) => operation());
    _storageQueue = pending.catchError((Object _) {});
    return pending;
  }

  Future<void> restore() async {
    try {
      final raw = await store.read();
      if (raw == null) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw const ApiException('登入回應格式異常');
      }
      final saved = AuthSession.fromJson(decoded);
      // 沿用 Swift：無 refresh token 的 session 僅保留 15 分鐘。
      if ((saved.refreshToken?.isNotEmpty ?? false) ||
          DateTime.now().difference(saved.savedAt) <=
              const Duration(minutes: 15)) {
        session = saved;
      } else {
        await store.clear();
      }
    } on FormatException {
      await store.clear();
    } on ApiException {
      await store.clear();
    } finally {
      restoring = false;
      notifyListeners();
    }
  }

  Future<void> login(
    String email,
    String password, {
    required bool remember,
  }) async {
    final generation = ++_generation;
    final payload = await _requestLogin(email, password);
    await _acceptAuth(payload, generation, email: email, remember: remember);
  }

  Future<Map<String, dynamic>> _requestLogin(String email, String password) =>
      api.request(
        'POST',
        '/auth/login',
        body: {'email': email.trim(), 'password': password},
      );

  Future<RegistrationResult> register(Map<String, dynamic> body) async {
    final generation = ++_generation;
    final email = (body['email'] as String).trim();
    final Map<String, dynamic> payload;
    try {
      payload = await api.request('POST', '/auth/register', body: body);
    } on ApiException catch (error) {
      if ((error.status == 400 || error.status == 409) &&
          error.message == 'User already exists with this email') {
        return RegistrationResult.emailInUse;
      }
      rethrow;
    }
    if (generation != _generation) throw const ApiException('登入狀態已變更');
    final user = payload['user'] ?? payload['userData'];
    if (payload['success'] == false ||
        user is! Map<String, dynamic> ||
        (user['userId'] ?? user['id'] ?? user['email']) == null) {
      throw const ApiException('無法確認註冊結果，請先嘗試登入。');
    }

    // 目前註冊成功只回傳 user。若後端已附登入憑證，直接使用該回應。
    final token = payload['token'] ?? payload['accessToken'];
    try {
      final loginPayload = token is String && token.isNotEmpty
          ? payload
          : await _requestLogin(email, body['password'] as String);
      await _acceptAuth(
        loginPayload,
        generation,
        email: email,
        remember: false,
      );
      return RegistrationResult.signedIn;
    } on Exception {
      if (generation != _generation) rethrow;
      // 帳號已建立，登入或本機儲存失敗都不應要求重新註冊。
      return RegistrationResult.loginRequired;
    }
  }

  Future<void> resetPassword({
    required String name,
    required String email,
    required String password,
  }) async {
    final payload = await api.request(
      'POST',
      '/auth/reset-password',
      body: {
        'name': name.trim(),
        'email': email.trim(),
        'newPassword': password,
      },
    );
    if (payload['success'] == false) {
      throw ApiException(payload['message'] as String? ?? '重設密碼失敗');
    }
  }

  Future<void> _acceptAuth(
    Map<String, dynamic> payload,
    int generation, {
    required String email,
    required bool remember,
  }) async {
    if (payload['success'] == false) {
      throw ApiException(payload['message'] as String? ?? '電子郵件或密碼錯誤');
    }
    final next = AuthSession.fromJson(payload);
    await _persist(() async {
      if (generation != _generation) throw const ApiException('登入狀態已變更');
      await store.write(jsonEncode(next.toJson()));
      await store.rememberEmail(remember ? email.trim() : null);
    });
    if (generation != _generation) throw const ApiException('登入狀態已變更');
    session = next;
    notifyListeners();
  }

  /// 同時收到多個 401 時只 refresh 一次；每個原請求最多重送一次。
  Future<Map<String, dynamic>> authorized(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final generation = _generation;
    final original = session;
    if (original == null) throw const ApiException('請先登入', status: 401);
    try {
      return await api.request(
        method,
        path,
        token: original.token,
        body: body,
        query: query,
        timeout: timeout,
      );
    } on ApiException catch (error) {
      if (error.status != 401) rethrow;
      if (generation != _generation) rethrow;
      if (session == null) rethrow;
      if (session!.token == original.token) await _refresh();
      final next = session;
      if (generation != _generation) throw const ApiException('登入狀態已變更');
      if (next == null) throw const ApiException('請重新登入', status: 401);
      try {
        return await api.request(
          method,
          path,
          token: next.token,
          body: body,
          query: query,
          timeout: timeout,
        );
      } on ApiException catch (retryError) {
        if (retryError.status == 401 && generation == _generation) {
          await _clear();
        }
        rethrow;
      }
    }
  }

  Future<void> _refresh() async {
    if (_refreshing != null) return _refreshing;
    final future = _performRefresh();
    _refreshing = future;
    try {
      await future;
    } finally {
      _refreshing = null;
    }
  }

  Future<void> _performRefresh() async {
    final original = session;
    final generation = _generation;
    final refresh = original?.refreshToken;
    if (refresh == null || refresh.isEmpty) {
      await _clear();
      throw const ApiException('登入已失效，請重新登入', status: 401);
    }
    try {
      final result = await api.request('POST', '/auth/refresh', token: refresh);
      final next = AuthSession.fromJson({
        ...result,
        'user': result['user'] ?? result['userData'] ?? original!.user,
        'refreshToken': result['refreshToken'] ?? refresh,
      });
      if (generation != _generation) throw const ApiException('登入狀態已變更');
      await _persist(() async {
        if (generation != _generation) throw const ApiException('登入狀態已變更');
        await store.write(jsonEncode(next.toJson()));
      });
      if (generation != _generation) throw const ApiException('登入狀態已變更');
      session = next;
    } on ApiException catch (error) {
      if (generation == _generation &&
          (error.status == 401 ||
              error.status == 403 ||
              error.status == null && error.message.startsWith('登入回應'))) {
        await _clear();
      }
      rethrow;
    }
  }

  Future<void> deleteAccount({
    required String accountId,
    required String password,
    required Future<void> Function() clearLocalData,
  }) async {
    final original = session;
    if (original == null || original.accountId != accountId) {
      throw const ApiException('登入狀態已變更，請重新登入');
    }
    if (password.isEmpty) throw const ApiException('請輸入目前密碼');
    if (_deleting) throw const ApiException('正在刪除帳號');
    _deleting = true;
    final generation = _generation;
    try {
      // 永久刪除只能由使用者確認後送出，不自動重送或接受其他 2xx。
      try {
        await api.request(
          'DELETE',
          '/user/account',
          token: original.token,
          body: {'password': password},
          expectedStatus: 204,
        );
      } on ApiException catch (error) {
        if (error.status == 401 && generation == _generation) {
          _welcomeNotice = (title: '登入已失效', detail: '請重新登入後再刪除帳號。');
          await _clear();
          return;
        }
        final message = switch (error.status) {
          400 => '請輸入目前密碼',
          403
              when error.message.startsWith(
                'This account cannot be self-deleted',
              ) =>
            '此帳號無法自行刪除，請聯絡管理員。',
          403 => '目前密碼不正確，請重新輸入。',
          404 => '找不到此帳號，請重新登入後確認。',
          429 => '嘗試次數過多，請稍後再試。',
          null => error.message,
          _ => '無法確認帳號是否已刪除，請稍後再試。',
        };
        throw ApiException(message, status: error.status);
      }

      // 回應晚於切換帳號時，仍應清除原帳號的資料，保留新的登入資訊。
      final current = generation == _generation;
      if (current) {
        _generation++;
        session = null;
      }
      String? warning;
      try {
        await Future.wait([
          if (current) _persist(store.clear),
          if (current) _persist(() => store.rememberEmail(null)),
          Future.sync(clearLocalData),
        ]);
      } catch (_) {
        // 遠端已刪除，不可要求使用者再次送出。
        warning = '部分本機資料未能清除，請檢查此裝置的儲存空間。';
      }
      if (current && _generation == generation + 1) {
        _welcomeNotice = (title: '您的帳號已成功刪除', detail: warning);
        notifyListeners();
      }
    } finally {
      _deleting = false;
    }
  }

  Future<void> logout() async {
    final refresh = session?.refreshToken;
    await _clear();
    if (refresh != null) {
      try {
        await api.request(
          'POST',
          '/auth/logout',
          body: {'refreshToken': refresh},
        );
      } on ApiException {
        /* 離線時仍完成本機登出。 */
      }
    }
  }

  Future<void> _clear() async {
    _generation++;
    session = null;
    notifyListeners();
    await _persist(store.clear);
  }
}
