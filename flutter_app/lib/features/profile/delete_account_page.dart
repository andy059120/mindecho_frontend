import 'package:flutter/cupertino.dart';

import '../../app/theme.dart';
import '../../core/network/api_client.dart';
import '../../shared/responsive_layout.dart';
import '../../shared/system_symbol.dart';
import '../../shared/widgets.dart';
import '../auth/auth_widgets.dart';
import '../dashboard/widgets.dart';
import 'profile_navigation_bar.dart';

class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({
    required this.email,
    required this.onDelete,
    super.key,
  });

  final String? email;
  final Future<void> Function(String) onDelete;

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final _password = TextEditingController();
  bool _agreed = false;
  bool _confirming = false;
  bool _busy = false;
  String? _error;

  bool get _ready => _agreed && _password.text.isNotEmpty && !_busy;

  @override
  void initState() {
    super.initState();
    _password.addListener(_changed);
  }

  void _changed() => setState(() => _error = null);

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_ready || _confirming) return;
    FocusScope.of(context).unfocus();
    _confirming = true;
    final confirmed = await confirm(
      context,
      title: '確定要永久刪除帳號嗎？',
      message: '刪除後無法復原，您也會立即登出。',
      action: '永久刪除',
      destructive: true,
    );
    _confirming = false;
    if (!mounted || !confirmed || !_ready) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // 成功或登入失效時由 AuthController 切換到歡迎頁。
      await widget.onDelete(_password.text);
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.status == 403) _password.clear();
      setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = '無法確認帳號是否已刪除，請稍後再試。');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: CupertinoPageScaffold(
      navigationBar: profileNavigationBar(context, '刪除帳號', canGoBack: !_busy),
      child: SafeArea(
        child: ContentFrame(
          maxWidth: 560,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SystemSymbol(
                  'exclamationmark.triangle.fill',
                  size: 42,
                  color: AppColors.orange,
                  fallback: CupertinoIcons.exclamationmark_triangle_fill,
                ),
                const SizedBox(height: 12),
                const Text(
                  '確定要刪除帳號嗎？',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.title,
                  ),
                ),
                if (widget.email?.isNotEmpty == true) ...[
                  const SizedBox(height: 6),
                  Text(
                    widget.email!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.mediumBrown),
                  ),
                ],
                const SizedBox(height: 24),
                const MindCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('以下資料將永久刪除', style: headingStyle),
                      _DataRow(CupertinoIcons.person, '帳號與個人資料'),
                      _DataRow(CupertinoIcons.chat_bubble_2, '所有 AI 對話紀錄'),
                      _DataRow(CupertinoIcons.book, '日記與身心狀態紀錄'),
                      _DataRow(CupertinoIcons.heart, '本機的時光寶盒、頭貼與日記草稿'),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                MindCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AuthField(
                        '目前密碼',
                        controller: _password,
                        secure: true,
                        enabled: !_busy,
                        autofillHints: const [AutofillHints.password],
                      ),
                      const SizedBox(height: 8),
                      Semantics(
                        enabled: !_busy,
                        checked: _agreed,
                        child: CupertinoButton(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          onPressed: _busy
                              ? null
                              : () => setState(() => _agreed = !_agreed),
                          child: Row(
                            children: [
                              Icon(
                                _agreed
                                    ? CupertinoIcons.checkmark_square_fill
                                    : CupertinoIcons.square,
                                color: AppColors.orange,
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text(
                                  '我了解刪除帳號後無法復原',
                                  style: TextStyle(
                                    fontSize: 15,
                                    height: 1.5,
                                    color: AppColors.mediumBrown,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_error != null)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              color: CupertinoColors.systemRed,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Semantics(
                        enabled: _ready,
                        child: CupertinoButton(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          borderRadius: BorderRadius.circular(12),
                          color: CupertinoColors.systemRed.withValues(
                            alpha: .85,
                          ),
                          disabledColor: CupertinoColors.systemGrey5,
                          onPressed: _ready ? _submit : null,
                          child: _busy
                              ? Semantics(
                                  label: '正在刪除帳號',
                                  child: const CupertinoActivityIndicator(),
                                )
                              : Text(
                                  '永久刪除帳號',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    color: _ready
                                        ? CupertinoColors.white
                                        : CupertinoColors.systemGrey,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _DataRow extends StatelessWidget {
  const _DataRow(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Row(
      children: [
        Icon(icon, size: 20, color: AppColors.orange),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 15,
              height: 1.45,
              color: AppColors.mediumBrown,
            ),
          ),
        ),
      ],
    ),
  );
}
