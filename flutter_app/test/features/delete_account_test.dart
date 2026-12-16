import 'dart:async';
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mindecho_flutter/app/app.dart';
import 'package:mindecho_flutter/app/theme.dart';
import 'package:mindecho_flutter/core/network/api_client.dart';
import 'package:mindecho_flutter/core/platform/local_media_store.dart';
import 'package:mindecho_flutter/core/platform/media_picker.dart';
import 'package:mindecho_flutter/features/auth/auth_controller.dart';
import 'package:mindecho_flutter/features/auth/welcome_page.dart';
import 'package:mindecho_flutter/features/dashboard/controller.dart';
import 'package:mindecho_flutter/features/dashboard/repository.dart';
import 'package:mindecho_flutter/features/profile/delete_account_page.dart';
import 'package:mindecho_flutter/features/profile/profile_page.dart';

import '../support.dart';
import 'dashboard_test.dart' show fixture, response;

void main() {
  final agreement = find.text('我了解刪除帳號後無法復原');
  final submit = find.widgetWithText(CupertinoButton, '永久刪除帳號');
  final field = find.byType(CupertinoTextField);

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('從個人檔案刪除，取消與密碼錯誤保留資料，成功後無法返回', (tester) async {
    // VM 中模擬無法存取 App Documents，另以檔案測試驗證正常清除路徑。
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) async => null,
    );
    final store = MemoryStore()
      ..email = 'test@example.com'
      ..value = jsonEncode(fixture('/api/auth/login'));
    final data = MemoryAccountStore();
    await data.write('treasure.v1', '[]');
    var attempts = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/api/user/account') {
        attempts++;
        if (attempts == 1) {
          return response({'message': 'Incorrect password.'}, 403);
        }
        return http.Response('', 204);
      }
      return response(fixture(request.url.path));
    });
    final auth = AuthController(ApiClient(client: client), store);
    await tester.pumpWidget(
      MindEchoApp(
        auth: auth,
        content: testChatContent,
        catalog: testCatalog,
        accountStore: data,
        mediaPicker: MediaPicker(pendingStore: MemoryAccountStore()),
      ),
    );
    await tester.pumpAndSettle();
    await tap(tester, find.text('關閉'));
    await tap(tester, find.text('個人檔案').last);
    await tester.scrollUntilVisible(
      find.text('刪除帳號'),
      350,
      scrollable: find
          .descendant(
            of: find.byType(ProfilePage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tap(tester, find.text('刪除帳號'));
    expect(tester.widget<CupertinoButton>(submit).onPressed, isNull);
    expect(tester.getSemantics(agreement), isSemantics(isEnabled: true));
    expect(tester.getSemantics(submit), isSemantics(isEnabled: false));
    expect(tester.widget<CupertinoTextField>(field).obscureText, isTrue);
    await tester.enterText(field, 'wrong');
    await tester.pump();
    expect(tester.widget<CupertinoButton>(submit).onPressed, isNull);
    await tap(tester, agreement);
    expect(tester.getSemantics(submit), isSemantics(isEnabled: true));
    await tap(tester, submit);
    await tap(tester, find.text('取消'));
    expect(attempts, 0);
    await tap(tester, submit);
    await tap(tester, find.text('永久刪除'));
    expect(find.textContaining('目前密碼不正確'), findsOneWidget);
    expect(tester.widget<CupertinoButton>(submit).onPressed, isNull);
    expect(auth.session, isNotNull);
    expect(data.values, isNotEmpty);
    await tester.enterText(field, 'correct');
    await tester.pump();
    expect(find.textContaining('目前密碼不正確'), findsNothing);
    await tap(tester, submit);
    await tap(tester, find.text('永久刪除'));
    expect(attempts, 2);
    expect(store.email, isNull);
    expect(data.values, isEmpty);
    expect(find.text('您的帳號已成功刪除'), findsOneWidget);
    expect(find.textContaining('未能清除'), kIsWeb ? findsNothing : findsOneWidget);
    await tap(tester, find.text('確定'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(WelcomePage), findsOneWidget);
    expect(find.byType(ProfilePage, skipOffstage: false), findsNothing);
    expect(find.byType(DeleteAccountPage, skipOffstage: false), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('已知 DEV 帳號在編輯個人資料後也不顯示刪除入口', (tester) async {
    final client = MockClient(
      (request) async => response({
        'user': {
          'id': 'u1',
          'name': '測試',
          if (request.method == 'GET') 'role': 'DEV',
        },
      }),
    );
    final auth = AuthController(ApiClient(client: client), MemoryStore())
      ..session = AuthSession.fromJson(
        fixture('/api/auth/login') as Map<String, dynamic>,
      );
    final controller = DashboardController(DashboardRepository(auth));
    await controller.loadProfile();
    await controller.updateProfile('test@example.com', '測試');
    await tester.pumpWidget(
      CupertinoApp(
        theme: appTheme,
        home: ProfilePage(
          controller: controller,
          media: LocalMediaStore('u1', MemoryAccountStore()),
          onDeleteAccount: (_) async => fail('不應送出請求'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('登出'), 350);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('登出'), findsOneWidget);
    expect(find.text('刪除帳號'), findsNothing);
  });

  testWidgets('小螢幕與大字體可捲動，送出期間禁止重複操作與系統返回', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final pending = Completer<void>();
    var calls = 0;
    await tester.pumpWidget(
      CupertinoApp(
        theme: appTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.5)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () => Navigator.of(context).push(
              CupertinoPageRoute<void>(
                builder: (_) => DeleteAccountPage(
                  email: 'long-address-for-testing@example.com',
                  onDelete: (_) {
                    calls++;
                    return pending.future;
                  },
                ),
              ),
            ),
            child: const Text('開啟'),
          ),
        ),
      ),
    );
    await tap(tester, find.text('開啟'));
    await tap(tester, agreement);
    expect(tester.widget<CupertinoButton>(submit).onPressed, isNull);
    await tester.enterText(field, 'test');
    await tester.pumpAndSettle();
    await tap(tester, submit);
    await tester.tap(find.text('永久刪除'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<CupertinoTextField>(field).enabled, isFalse);
    expect(find.text('永久刪除帳號'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(DeleteAccountPage), findsOneWidget);
    expect(calls, 1);
    pending.completeError(const ApiException('嘗試次數過多，請稍後再試。'));
    await tester.pumpAndSettle();
    expect(find.textContaining('嘗試次數過多'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(DeleteAccountPage), findsNothing);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
