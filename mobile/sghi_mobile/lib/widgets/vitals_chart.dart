import 'package:flutter/material.dart';
import '../theme/sghi_theme.dart';

/// Mini-graphique constantes (équivalent `VitalsChart.vue`).
class VitalsChart extends StatelessWidget {
  const VitalsChart({
    super.key,
    required this.title,
    required this.labels,
    required this.values,
  });

  final String title;
  final List<String> labels;
  final List<num?> values;

  @override
  Widget build(BuildContext context) {
    final pts = <double>[];
    for (final v in values) {
      if (v != null) pts.add(v.toDouble());
    }
    if (pts.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: SghiTheme.tealSoftOf(context),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          '$title — aucune donnée',
          style: TextStyle(fontSize: 12, color: SghiTheme.inkMutedOf(context)),
        ),
      );
    }
    final min = pts.reduce((a, b) => a < b ? a : b);
    final max = pts.reduce((a, b) => a > b ? a : b);
    final range = (max - min).abs() < 0.001 ? 1.0 : (max - min);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: SghiTheme.tealSoftOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SghiTheme.borderOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: SghiTheme.inkOf(context),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 80,
            child: CustomPaint(
              painter: _LinePainter(pts, min, range),
              size: const Size(double.infinity, 80),
            ),
          ),
          if (labels.isNotEmpty)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(labels.first, style: TextStyle(fontSize: 10, color: SghiTheme.inkMutedOf(context))),
                Text(labels.last, style: TextStyle(fontSize: 10, color: SghiTheme.inkMutedOf(context))),
              ],
            ),
        ],
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.values, this.min, this.range);
  final List<double> values;
  final double min;
  final double range;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = SghiTheme.teal
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1).clamp(1, 999)) * size.width;
      final y = size.height - ((values[i] - min) / range) * (size.height - 8) - 4;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
