@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindecho_flutter/core/platform/local_media_store.dart';

import '../support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('本機頭貼與寶盒檔案依帳號移除，包含已遺失索引的檔案', () async {
    final root = await Directory.systemTemp.createTemp('account-media-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => root.path);
    addTearDown(() async {
      messenger.setMockMethodCallHandler(channel, null);
      await root.delete(recursive: true);
    });
    final media = LocalMediaStore('a', MemoryAccountStore());
    final other = LocalMediaStore('b', MemoryAccountStore());
    final avatar = File(await media.path('avatar.jpg'));
    final video = File(await media.path('clip.mp4'));
    final keep = File(await other.path('avatar.jpg'));
    for (final file in [avatar, video, keep]) {
      await file.writeAsBytes([1]);
    }
    await media.store.write('avatar', 'avatar.jpg');
    await media.clearAccountData();
    expect(await avatar.parent.exists(), isFalse);
    expect(await media.store.read('avatar'), isNull);
    expect(await keep.exists(), isTrue);
    await media.clearAccountData();
    await expectLater(
      LocalMediaStore('', MemoryAccountStore()).clearAccountData(),
      throwsFormatException,
    );
    expect(await keep.exists(), isTrue);
  });
}
