import 'package:flutter/cupertino.dart';

import '../../shared/swift_detail_navigation_bar.dart';

SwiftDetailNavigationBar profileNavigationBar(
  BuildContext context,
  String title, {
  Color backgroundColor = CupertinoColors.white,
  bool canGoBack = true,
}) => SwiftDetailNavigationBar(
  child: CupertinoNavigationBar(
    padding: const EdgeInsetsDirectional.only(start: 24, end: 16),
    middle: Text(title),
    automaticallyImplyLeading: false,
    automaticBackgroundVisibility: false,
    backgroundColor: backgroundColor,
    border: null,
    leading: canGoBack
        ? Semantics(
            label: '返回',
            button: true,
            excludeSemantics: true,
            onTap: () => Navigator.pop(context),
            child: CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              onPressed: () => Navigator.pop(context),
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: CupertinoColors.white.withValues(alpha: .9),
                  boxShadow: const [
                    BoxShadow(color: Color(0x08000000), blurRadius: 4),
                  ],
                ),
                child: const Icon(
                  CupertinoIcons.chevron_left,
                  size: 20,
                  color: CupertinoColors.label,
                ),
              ),
            ),
          )
        : null,
  ),
);
