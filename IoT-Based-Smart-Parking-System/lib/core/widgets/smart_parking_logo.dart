import 'package:flutter/material.dart';

class SmartParkingLogo extends StatelessWidget {
  const SmartParkingLogo({
    super.key,
    this.size = 36,
    this.borderRadius = 10,
    this.backgroundColor,
    this.strokeColor = Colors.white,
  });

  final double size;
  final double borderRadius;
  final Color? backgroundColor;
  final Color strokeColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor ?? const Color(0xFF334155),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Center(
        child: CustomPaint(
          size: Size.square(size * 0.6),
          painter: _PulsePainter(strokeColor: strokeColor),
        ),
      ),
    );
  }
}

class _PulsePainter extends CustomPainter {
  const _PulsePainter({required this.strokeColor});

  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.09
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(0, size.height * 0.55)
      ..lineTo(size.width * 0.2, size.height * 0.55)
      ..lineTo(size.width * 0.34, size.height * 0.28)
      ..lineTo(size.width * 0.48, size.height * 0.74)
      ..lineTo(size.width * 0.62, size.height * 0.42)
      ..lineTo(size.width, size.height * 0.42);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _PulsePainter oldDelegate) {
    return oldDelegate.strokeColor != strokeColor;
  }
}
