import 'package:flutter/cupertino.dart';

/// 使用 Flutter 字形，並為沒有合適字形的主要插圖繪製獨立圖示。
class AndroidSymbol extends StatelessWidget {
  const AndroidSymbol({
    required this.name,
    required this.size,
    required this.weight,
    required this.color,
    required this.fallback,
    super.key,
  });

  final String name, weight;
  final double size;
  final Color color;
  final IconData fallback;

  @override
  Widget build(BuildContext context) {
    final resolvedColor = CupertinoDynamicColor.resolve(color, context);
    final illustration = _illustrations[name];
    if (illustration != null) {
      return CustomPaint(
        size: Size.square(size),
        painter: _SymbolPainter(illustration, resolvedColor, weight),
      );
    }
    // Cupertino 的雙對話框字形在同一字級下比 iOS 的字形窄。
    final iconSize = name == 'bubble.left.and.bubble.right'
        ? size * 1.38
        : size;
    return Icon(_icons[name] ?? fallback, size: iconSize, color: resolvedColor);
  }
}

const _icons = <String, IconData>{
  'arrow.right.circle.fill': CupertinoIcons.arrow_right_circle_fill,
  'book.closed.fill': CupertinoIcons.book_fill,
  'book.fill': CupertinoIcons.book_fill,
  'bubble.left': CupertinoIcons.bubble_left,
  'bubble.left.and.bubble.right': CupertinoIcons.bubble_left_bubble_right,
  'calendar': CupertinoIcons.calendar,
  'checkmark.shield.fill': CupertinoIcons.checkmark_shield_fill,
  'cloud.rain.fill': CupertinoIcons.cloud_rain_fill,
  'cross.case.fill': CupertinoIcons.bandage_fill,
  'envelope.fill': CupertinoIcons.envelope_fill,
  'exclamationmark.triangle.fill': CupertinoIcons.exclamationmark_triangle_fill,
  'eye.fill': CupertinoIcons.eye_fill,
  'eye.slash.fill': CupertinoIcons.eye_slash_fill,
  'heart.circle.fill': CupertinoIcons.heart_circle_fill,
  'leaf': CupertinoIcons.leaf_arrow_circlepath,
  'leaf.fill': CupertinoIcons.leaf_arrow_circlepath,
  'lifepreserver': CupertinoIcons.scope,
  'link': CupertinoIcons.link,
  'list.clipboard.fill': CupertinoIcons.doc_on_clipboard_fill,
  'lock.rotation': CupertinoIcons.lock_rotation,
  'lock.shield': CupertinoIcons.lock_shield,
  'pencil.and.outline': CupertinoIcons.pencil_outline,
  'person.2.fill': CupertinoIcons.person_2_fill,
  'person.3.fill': CupertinoIcons.person_3_fill,
  'person.text.rectangle': CupertinoIcons.person_crop_rectangle,
  'phone.connection.fill': CupertinoIcons.phone_fill_arrow_up_right,
  'phone.fill': CupertinoIcons.phone_fill,
  'shield.lefthalf.fill': CupertinoIcons.shield_lefthalf_fill,
  'sparkles': CupertinoIcons.sparkles,
  'suitcase.fill': CupertinoIcons.briefcase_fill,
  'waveform.path.ecg': CupertinoIcons.waveform_path_ecg,
};

enum _Illustration {
  mind,
  heartNote,
  aroundTheClock,
  lungs,
  stretch,
  key,
  trend,
}

const _illustrations = {
  'brain.head.profile': _Illustration.mind,
  'heart.text.square': _Illustration.heartNote,
  'clock.arrow.circlepath': _Illustration.aroundTheClock,
  'lungs.fill': _Illustration.lungs,
  'figure.flexibility': _Illustration.stretch,
  'key.fill': _Illustration.key,
  'chart.line.uptrend.xyaxis': _Illustration.trend,
};

class _SymbolPainter extends CustomPainter {
  const _SymbolPainter(this.illustration, this.color, this.weight);

  final _Illustration illustration;
  final Color color;
  final String weight;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final ink = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = switch (weight) {
        'light' => 1.2,
        'medium' => 1.65,
        'semibold' => 1.85,
        'bold' => 2.05,
        _ => 1.5,
      };
    switch (illustration) {
      case _Illustration.mind:
        canvas.translate(24, 0);
        canvas.scale(-1, 1);
        canvas.drawPath(
          Path()
            ..moveTo(8, 21.5)
            ..lineTo(8, 17.8)
            ..cubicTo(4.8, 16.3, 3.2, 13.4, 3.2, 10)
            ..cubicTo(3.2, 5.1, 6.7, 2.4, 11, 2.4)
            ..cubicTo(15.5, 2.4, 18.5, 5.3, 19, 9)
            ..lineTo(21.1, 12.4)
            ..quadraticBezierTo(21.5, 13.5, 20.3, 13.5)
            ..lineTo(18.9, 13.5)
            ..lineTo(18.3, 16.8)
            ..quadraticBezierTo(18.1, 18.1, 16.7, 18.1)
            ..lineTo(14.5, 18.1)
            ..lineTo(14.5, 21.5),
          ink,
        );
        canvas.drawPath(
          Path()
            ..moveTo(11, 12.6)
            ..cubicTo(8.7, 13.8, 6.6, 11.8, 7.4, 9.8)
            ..cubicTo(6.1, 7.6, 8.6, 5.4, 10.6, 6.5)
            ..cubicTo(12.4, 5, 15, 6.4, 14.7, 8.3)
            ..cubicTo(16.6, 10, 14.9, 12.8, 13, 12.6)
            ..lineTo(13.4, 14.5)
            ..moveTo(10.6, 6.5)
            ..quadraticBezierTo(10.1, 8.8, 12, 9.4)
            ..moveTo(7.4, 9.8)
            ..quadraticBezierTo(10.7, 8.6, 11, 12.6),
          ink,
        );
      case _Illustration.heartNote:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(2.5, 2.5, 21.5, 21.5),
            const Radius.circular(2.5),
          ),
          ink,
        );
        canvas.drawPath(
          Path()
            ..moveTo(8.8, 11.1)
            ..cubicTo(7.7, 10.2, 5.9, 8.8, 5.9, 7.5)
            ..cubicTo(5.9, 5.8, 7.7, 5.4, 8.8, 6.6)
            ..cubicTo(9.9, 5.4, 11.7, 5.8, 11.7, 7.5)
            ..cubicTo(11.7, 8.8, 9.9, 10.2, 8.8, 11.1)
            ..close(),
          Paint()..color = color,
        );
        canvas.drawLine(const Offset(6, 14.2), const Offset(18, 14.2), ink);
        canvas.drawLine(const Offset(6, 17.7), const Offset(15.3, 17.7), ink);
      case _Illustration.aroundTheClock:
        canvas.drawArc(
          const Rect.fromLTRB(2.5, 2.5, 21.5, 21.5),
          -.65,
          5.68,
          false,
          ink,
        );
        canvas.drawPath(
          Path()
            ..moveTo(12.5, 1.1)
            ..lineTo(15.1, 3)
            ..lineTo(12.5, 4.9)
            ..moveTo(12, 6.6)
            ..lineTo(12, 12)
            ..lineTo(15.8, 14),
          ink,
        );
      case _Illustration.trend:
        canvas.drawPath(
          Path()
            ..moveTo(3, 3)
            ..lineTo(3, 21)
            ..lineTo(21, 21)
            ..moveTo(6, 16.5)
            ..lineTo(10.3, 11.2)
            ..lineTo(14.4, 13.2)
            ..lineTo(21, 5.4)
            ..moveTo(16.5, 5.4)
            ..lineTo(21, 5.4)
            ..lineTo(21, 9.9),
          ink,
        );
      case _Illustration.lungs:
        canvas.drawPath(
          Path()
            ..moveTo(12, 2.5)
            ..lineTo(12, 9)
            ..lineTo(8.8, 12)
            ..moveTo(12, 9)
            ..lineTo(15.2, 12),
          ink,
        );
        final lobe = Path()
          ..moveTo(9.9, 8.4)
          ..cubicTo(9.4, 4.2, 6.6, 5.4, 4.7, 8)
          ..cubicTo(2.6, 11, 1.8, 16.1, 2.7, 19.5)
          ..quadraticBezierTo(3.1, 21.2, 5.4, 20.7)
          ..lineTo(8.8, 19.7)
          ..quadraticBezierTo(10, 19.2, 10, 17.3)
          ..close();
        ink.style = PaintingStyle.fill;
        canvas.drawPath(lobe, ink);
        canvas.translate(24, 0);
        canvas.scale(-1, 1);
        canvas.drawPath(lobe, ink);
      case _Illustration.stretch:
        canvas.drawCircle(const Offset(13.8, 5), 2.1, ink);
        canvas.drawPath(
          Path()
            ..moveTo(3, 7.5)
            ..lineTo(9, 10.4)
            ..lineTo(12, 8.7)
            ..lineTo(17.3, 10)
            ..lineTo(21, 6.6)
            ..moveTo(12, 8.7)
            ..lineTo(10.4, 14)
            ..lineTo(5, 19.9)
            ..moveTo(10.4, 14)
            ..lineTo(16.2, 15.3)
            ..lineTo(20.8, 20.6),
          ink,
        );
      case _Illustration.key:
        final bow = Path()
          ..fillType = PathFillType.evenOdd
          ..addOval(const Rect.fromLTRB(10, 2.2, 22, 14.2))
          ..addOval(const Rect.fromLTRB(15.4, 4.6, 19.4, 8.6));
        ink.style = PaintingStyle.fill;
        canvas.drawPath(bow, ink);
        canvas.drawPath(
          Path()
            ..moveTo(11.3, 9.8)
            ..lineTo(2.3, 18.8)
            ..lineTo(2.3, 22)
            ..lineTo(6.6, 22)
            ..lineTo(6.6, 19.1)
            ..lineTo(9.4, 19.1)
            ..lineTo(9.4, 16.5)
            ..lineTo(14.2, 12.6)
            ..close(),
          ink,
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SymbolPainter oldDelegate) =>
      oldDelegate.illustration != illustration ||
      oldDelegate.color != color ||
      oldDelegate.weight != weight;
}
