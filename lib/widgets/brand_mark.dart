import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Marca de Audixa (el triángulo con la onda de audio del logo).
///
/// Se dibuja con un `CustomPainter` para que escale a cualquier tamaño sin
/// cargar imágenes y para poder usar el degradado de la marca.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40, this.colorful = true});

  final double size;

  /// Si es `false` usa un color plano (por ejemplo, blanco sobre un degradado).
  final bool colorful;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BrandMarkPainter(
          colorful: colorful,
          color: colorful ? null : Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  const _BrandMarkPainter({required this.colorful, this.color});

  final bool colorful;
  final Color? color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * .075
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (colorful) {
      paint.shader = AppTheme.brandGradient.createShader(
        Rect.fromLTWH(0, 0, w, h),
      );
    } else {
      paint.color = color ?? Colors.white;
    }

    // Triángulo de reproducción redondeado.
    final tri = Path()
      ..moveTo(w * .36, h * .10)
      ..lineTo(w * .92, h * .50)
      ..lineTo(w * .36, h * .90)
      ..close();
    canvas.drawPath(tri, paint);

    // Onda dentro del triángulo.
    final wave = Path()
      ..moveTo(w * .44, h * .50)
      ..cubicTo(w * .50, h * .30, w * .56, h * .30, w * .58, h * .50)
      ..cubicTo(w * .60, h * .70, w * .66, h * .70, w * .68, h * .50);
    canvas.drawPath(wave, paint..strokeWidth = w * .065);
  }

  @override
  bool shouldRepaint(_BrandMarkPainter old) =>
      old.colorful != colorful || old.color != color;
}
