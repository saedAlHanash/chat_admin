import 'dart:math' as math;

import 'package:flutter/material.dart';

class ChatPatternBackground extends StatelessWidget {
  const ChatPatternBackground({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ColoredBox(
      color: isDark ? const Color(0xFF0F1117) : const Color(0xFFECEEF3),
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: CustomPaint(
              painter: _ChatDoodlePainter(isDark: isDark),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _ChatDoodlePainter extends CustomPainter {
  const _ChatDoodlePainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final baseColor = isDark ? const Color(0xFF9F8BFF) : const Color(0xFF5B508A);
    final strokePaint = Paint()
      ..color = baseColor.withValues(alpha: isDark ? 0.08 : 0.065)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final dotPaint = Paint()
      ..color = baseColor.withValues(alpha: isDark ? 0.07 : 0.055)
      ..style = PaintingStyle.fill;

    const tile = 110.0;
    final cols = (size.width / tile).ceil() + 1;
    final rows = (size.height / tile).ceil() + 1;

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final ox = c * tile + (r.isOdd ? tile * 0.45 : 0);
        final oy = r * tile;
        final seed = (r * 31 + c * 17) % 5;

        canvas.save();
        canvas.translate(ox, oy);

        switch (seed) {
          case 0:
            // Minimal chat bubble
            final rect = RRect.fromRectAndRadius(
              const Rect.fromLTWH(16, 18, 28, 19),
              const Radius.circular(8),
            );
            canvas.drawRRect(rect, strokePaint);
            canvas.drawLine(const Offset(23, 25), const Offset(36, 25), strokePaint);
            canvas.drawLine(const Offset(23, 30), const Offset(31, 30), strokePaint);
            canvas.drawCircle(const Offset(76, 68), 2.5, dotPaint);
            break;
          case 1:
            // Tiny dumbbell
            canvas.save();
            canvas.translate(36, 36);
            canvas.rotate(-math.pi / 6);
            canvas.drawLine(const Offset(-11, 0), const Offset(11, 0), strokePaint);
            canvas.drawRRect(
              RRect.fromRectAndRadius(const Rect.fromLTWH(-16, -7, 5, 14), const Radius.circular(2)),
              strokePaint,
            );
            canvas.drawRRect(
              RRect.fromRectAndRadius(const Rect.fromLTWH(11, -7, 5, 14), const Radius.circular(2)),
              strokePaint,
            );
            canvas.restore();
            canvas.drawCircle(const Offset(80, 22), 2.0, dotPaint);
            break;
          case 2:
            // Sparkle star
            const cx = 42.0;
            const cy = 28.0;
            final p = Path()
              ..moveTo(cx, cy - 9)
              ..quadraticBezierTo(cx, cy, cx + 9, cy)
              ..quadraticBezierTo(cx, cy, cx, cy + 9)
              ..quadraticBezierTo(cx, cy, cx - 9, cy)
              ..quadraticBezierTo(cx, cy, cx, cy - 9);
            canvas.drawPath(p, strokePaint);
            canvas.drawCircle(const Offset(18, 72), 2.2, dotPaint);
            break;
          case 3:
            // Small heart
            const hx = 30.0;
            const hy = 30.0;
            final heart = Path()
              ..moveTo(hx, hy + 8)
              ..cubicTo(hx - 14, hy - 2, hx - 10, hy - 12, hx, hy - 4)
              ..cubicTo(hx + 10, hy - 12, hx + 14, hy - 2, hx, hy + 8);
            canvas.drawPath(heart, strokePaint);
            canvas.drawCircle(const Offset(72, 74), 2.0, dotPaint);
            break;
          default:
            // Double checkmark
            final check = Path()
              ..moveTo(22, 34)
              ..lineTo(27, 39)
              ..lineTo(37, 27);
            canvas.drawPath(check, strokePaint);
            final check2 = Path()
              ..moveTo(29, 39)
              ..lineTo(39, 27);
            canvas.drawPath(check2, strokePaint);
            canvas.drawCircle(const Offset(68, 28), 2.2, dotPaint);
            break;
        }

        // Extra light dot spacing
        canvas.drawCircle(const Offset(88, 92), 1.8, dotPaint);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
