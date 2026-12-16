import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mindecho_flutter/app/main_shell.dart';
import 'package:mindecho_flutter/features/auth/login_page.dart';
import 'package:mindecho_flutter/features/auth/register_page.dart';

import 'auth_ui_test.dart' show startApp;
import 'dashboard_test.dart' show fixture, response;

const email = 'new@example.com';

Future<void> tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> submitForm(WidgetTester tester) async {
  final fields = find.byType(CupertinoTextField);
  await tester.enterText(fields.at(0), email);
  await tester.enterText(fields.at(1), 'test-password');
  await tester.enterText(fields.at(2), 'test-password');
  await tester.pump();
  await tap(tester, find.text('下一步'));
  await tester.enterText(fields.at(0), '測試');
  await tap(tester, find.text('其他'));
  await tap(tester, find.text('大學或專科、技術學院(或同等學歷)'));
  await tap(tester, find.text('選擇出生年月'));
  await tap(tester, find.text('確認'));
  await tester.enterText(fields.at(2), '聯絡人');
  await tester.enterText(fields.at(3), '朋友');
  await tester.enterText(fields.at(4), '0000000000');
  await tester.enterText(fields.at(5), '測試文字');
  for (var i = 0; i < 6; i++) {
    await tap(tester, find.byKey(ValueKey('privacy-consent-$i')));
  }
  await tap(tester, find.text('創建帳戶'));
}

void main() {
  for (final scenario in ['完成登入', '自動登入失敗', '信箱已註冊']) {
    testWidgets('註冊表單送出後正確跳轉：$scenario', (tester) async {
      var registrations = 0;
      var logins = 0;
      const user = {'userId': 'new-user', 'email': email};
      final auth = await startApp(
        tester,
        client: MockClient((request) async {
          switch (request.url.path) {
            case '/api/auth/register':
              registrations++;
              if (scenario == '信箱已註冊') {
                return response({
                  'message': 'User already exists with this email',
                }, 400);
              }
              return response({
                'message': 'User registered successfully',
                'user': user,
              }, 201);
            case '/api/auth/login':
              logins++;
              if (scenario == '自動登入失敗') throw http.ClientException('offline');
              return response({
                'token': 'new-session',
                'userData': user,
                'success': true,
              });
            default:
              return response(fixture(request.url.path));
          }
        }),
      );
      if (scenario == '信箱已註冊') {
        await tap(tester, find.text('立即登入'));
        await tap(tester, find.text('立即註冊'));
      } else {
        await tap(tester, find.text('建立新帳號'));
      }
      await submitForm(tester);
      if (scenario == '完成登入') {
        expect(auth.session?.accountId, 'new-user');
        expect(find.byType(MainShell, skipOffstage: false), findsOneWidget);
      } else {
        expect(auth.session, isNull);
        expect(
          find.text(scenario == '信箱已註冊' ? '此電子郵件已註冊' : '帳號已建立'),
          findsOneWidget,
        );
        await tap(tester, find.text('前往登入'));
        expect(find.byType(LoginPage, skipOffstage: false), findsOneWidget);
        final fields = find.byType(CupertinoTextField);
        expect(
          tester.widget<CupertinoTextField>(fields.first).controller!.text,
          email,
        );
        expect(
          tester.widget<CupertinoTextField>(fields.last).controller!.text,
          isEmpty,
        );
      }
      expect(find.byType(RegisterPage, skipOffstage: false), findsNothing);
      expect(registrations, 1);
      expect(logins, scenario == '信箱已註冊' ? 0 : 1);
      expect(tester.takeException(), isNull);
    });
  }
}
