import 'package:flutter/material.dart';

import '../utils/ar_module_colors.dart';

class SpeechBubble extends StatelessWidget {
  final Widget child;

  const SpeechBubble({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SpeechBubblePainter(),
      child: child,
    );
  }
}

class _SpeechBubblePainter extends CustomPainter {
  @override
  void paint(
      Canvas canvas,
      Size size,
      ) {
    final shadowPaint = Paint()
      ..color = ARModuleColors.lightShadow
      ..maskFilter = const MaskFilter.blur(
        BlurStyle.normal,
        10,
      );

    final fillPaint = Paint()
      ..color = ARModuleColors.white
      ..style = PaintingStyle.fill;

    final path = Path();

    final bubbleRect = Rect.fromLTWH(
      14,
      0,
      size.width - 14,
      size.height - 8,
    );

    path.addRRect(
      RRect.fromRectAndRadius(
        bubbleRect,
        const Radius.circular(24),
      ),
    );

    path.moveTo(
      43,
      size.height - 19,
    );

    path.quadraticBezierTo(
      30,
      size.height + 1,
      3,
      size.height - 3,
    );

    path.quadraticBezierTo(
      24,
      size.height - 9,
      31,
      size.height - 29,
    );

    path.close();

    canvas.drawPath(
      path.shift(
        const Offset(0, 4),
      ),
      shadowPaint,
    );

    canvas.drawPath(
      path,
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(
      covariant CustomPainter oldDelegate,
      ) {
    return false;
  }
}