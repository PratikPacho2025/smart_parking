import 'package:flutter/material.dart';

import '../models/parking_slot.dart';

class MiniBarChart extends StatelessWidget {
  const MiniBarChart({super.key, required this.data});

  final List<PredictionPoint> data;

  @override
  Widget build(BuildContext context) {
    final max = data
        .map((e) => e.occupancy)
        .reduce((value, element) => value > element ? value : element);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: data
          .map(
            (point) => Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 500),
                      curve: Curves.easeOutCubic,
                      height: (point.occupancy / max) * 140,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(point.hour, style: Theme.of(context).textTheme.labelSmall),
                  ],
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

class MiniLineChart extends StatelessWidget {
  const MiniLineChart({super.key, required this.data});

  final List<PredictionPoint> data;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _LineChartPainter(
        data: data,
        lineColor: Theme.of(context).colorScheme.secondary,
        axisColor: Theme.of(context).colorScheme.outline,
      ),
      child: const SizedBox(height: 180),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  _LineChartPainter({required this.data, required this.lineColor, required this.axisColor});

  final List<PredictionPoint> data;
  final Color lineColor;
  final Color axisColor;

  @override
  void paint(Canvas canvas, Size size) {
    final axisPaint = Paint()
      ..color = axisColor.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height - 8), Offset(size.width, size.height - 8), axisPaint);

    final max = data
        .map((e) => e.occupancy)
        .reduce((value, element) => value > element ? value : element)
        .toDouble();

    final points = <Offset>[];
    for (var i = 0; i < data.length; i++) {
      final dx = (i / (data.length - 1)) * size.width;
      final dy = size.height - 16 - ((data[i].occupancy / max) * (size.height - 32));
      points.add(Offset(dx, dy));
    }

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    final path = Path();
    path.moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(path, linePaint);

    final pointPaint = Paint()..color = lineColor;
    for (final point in points) {
      canvas.drawCircle(point, 4, pointPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) {
    return oldDelegate.data != data ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.axisColor != axisColor;
  }
}