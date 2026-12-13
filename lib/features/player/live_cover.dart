import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import 'beat.dart';

/// Efectos visuales que reaccionan con la música. Se cambian deslizando
/// (swipe) sobre la carátula en "Reproduciendo".
enum LiveStyle { vinyl, ripple, orbit, bars, cover }

extension LiveStyleLabel on LiveStyle {
  IconData get icon => switch (this) {
        LiveStyle.vinyl => Icons.album_rounded,
        LiveStyle.ripple => Icons.water_drop_rounded,
        LiveStyle.orbit => Icons.blur_circular_rounded,
        LiveStyle.bars => Icons.graphic_eq_rounded,
        LiveStyle.cover => Icons.music_note_rounded,
      };

  /// Posición de este efecto en la lista (para el indicador de páginas).
  int get index => LiveStyle.values.indexOf(this);

  /// Nombre traducido del efecto.
  String label(AppStrings t) => switch (this) {
        LiveStyle.vinyl => t.effectVinyl,
        LiveStyle.ripple => t.effectRipple,
        LiveStyle.orbit => t.effectOrbit,
        LiveStyle.bars => t.effectBars,
        LiveStyle.cover => t.effectCover,
      };
}

/// Carátula viva: un [CustomPaint] cuadrado que dibuja el efecto [style] con
/// el pulso que entrega [BeatClock].
///
/// Cada `CustomPainter` hace `repaint: clock`, así que a 60 fps **solo se
/// redibuja el canvas**, nunca la pantalla completa.
class LiveCover extends StatelessWidget {
  const LiveCover({
    super.key,
    required this.clock,
    required this.shape,
    required this.style,
    required this.playing,
    required this.title,
    required this.artist,
  });

  final BeatClock clock;
  final SongShape shape;
  final LiveStyle style;
  final bool playing;
  final String title;
  final String artist;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Fondo común para todos los efectos.
          const DecoratedBox(
            decoration: BoxDecoration(gradient: AppTheme.brandGradient),
          ),
          RepaintBoundary(
            child: CustomPaint(
              painter: _LivePainter(
                clock: clock,
                shape: shape,
                style: style,
                playing: playing,
                title: title,
                artist: artist,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LivePainter extends CustomPainter {
  _LivePainter({
    required this.clock,
    required this.shape,
    required this.style,
    required this.playing,
    required this.title,
    required this.artist,
  }) : super(repaint: clock);

  final BeatClock clock;
  final SongShape shape;
  final LiveStyle style;
  final bool playing;
  final String title;
  final String artist;

  @override
  void paint(Canvas canvas, Size size) {
    switch (style) {
      case LiveStyle.vinyl:
        _paintVinyl(canvas, size);
      case LiveStyle.ripple:
        _paintRipple(canvas, size);
      case LiveStyle.orbit:
        _paintOrbit(canvas, size);
      case LiveStyle.bars:
        _paintBars(canvas, size);
      case LiveStyle.cover:
        _paintCover(canvas, size);
    }
  }

  @override
  bool shouldRepaint(_LivePainter old) =>
      old.style != style ||
      old.shape != shape ||
      old.playing != playing ||
      old.title != title ||
      old.artist != artist ||
      old.clock != clock;

  // --- Utilidades -----------------------------------------------------------

  /// Texto dibujado en el canvas (título cuando el efecto es el disco).
  void _drawText(
    Canvas canvas,
    String text,
    Offset center,
    double maxWidth,
    TextStyle style, {
    double letterSpacing = 0,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(letterSpacing: letterSpacing),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    painter.paint(canvas, center - Offset(painter.width / 2, painter.height / 2));
  }

  // --- 1. Disco de vinilo ---------------------------------------------------

  void _paintVinyl(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final angle = clock.musicSeconds * 2 * math.pi / 5; // ~5 s por vuelta
    final pulse = .5 + .5 * clock.energy;

    // Halo que respira con el golpe.
    final halo = Paint()
      ..shader = ui.Gradient.radial(
        c,
        s * (.30 + .05 * pulse),
        [Colors.white.withValues(alpha: .22 * pulse), Colors.transparent],
      );
    canvas.drawCircle(c, s * (.30 + .05 * pulse), halo);

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);

    final record = Paint()
      ..shader = ui.Gradient.radial(
        Offset.zero,
        s * .30,
        [const Color(0xFF1B1330), const Color(0xFF06040F)],
      );
    canvas.drawCircle(Offset.zero, s * .30, record);

    // Surcos.
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..color = Colors.white.withValues(alpha: .10);
    for (var i = 1; i <= 12; i++) {
      canvas.drawCircle(Offset.zero, s * (.30 * i / 13), groove);
    }

    // Destello del vinilo (gira con el disco).
    final sheen = Paint()
      ..shader = ui.Gradient.linear(
        Offset(-s * .3, -s * .3),
        Offset(s * .3, s * .3),
        [Colors.white.withValues(alpha: .16), Colors.transparent],
        [0, .55],
      );
    canvas.drawCircle(Offset.zero, s * .295, sheen);

    // Etiqueta central con el degradado de la marca.
    final label = Paint()
      ..shader = AppTheme.brandGradient.createShader(
        Rect.fromCircle(center: Offset.zero, radius: s * .11),
      );
    canvas.drawCircle(Offset.zero, s * .105 * (1 + .05 * clock.energy), label);
    canvas.drawCircle(
      Offset.zero,
      s * .012,
      Paint()..color = Colors.white.withValues(alpha: .9),
    );
    canvas.restore();

    // Título fijo (no gira, como en un reproductor real) sobre un velo tenue
    // para que se lea sobre cualquier parte del degradado.
    final scrim = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: c.translate(0, s * .385),
        width: s * .74,
        height: s * .115,
      ),
      Radius.circular(s * .03),
    );
    canvas.drawRRect(scrim, Paint()..color = const Color(0x4D000000));
    _drawText(
      canvas,
      title,
      c.translate(0, s * .36),
      s * .8,
      const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
    );
    _drawText(
      canvas,
      artist,
      c.translate(0, s * .40),
      s * .7,
      TextStyle(color: Colors.white.withValues(alpha: .7), fontSize: 11),
    );
  }

  // --- 2. Ondas de agua (ripple) -------------------------------------------

  void _paintRipple(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);

    // Tres ondas desfasadas; cada golpe empuja una nueva hacia fuera.
    final wave = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final progress = (Beat.at(clock.position, bpm: shape.bpm).phase + i / 3) % 1;
      final radius = s * (.10 + .32 * progress) * (1 + .1 * clock.energy);
      final alpha = (1 - progress) * (.55 + .35 * clock.energy);
      wave
        ..color = Colors.white.withValues(alpha: alpha * .8)
        ..strokeWidth = 1.5 + 2.5 * (1 - progress);
      _drawBlob(canvas, wave, c, radius, clock.musicSeconds * .8 + i);
    }

    // Núcleo que respira.
    final core = ui.Gradient.radial(
      c,
      s * .14,
      [Colors.white.withValues(alpha: .30 + .25 * clock.energy), Colors.transparent],
    );
    canvas.drawCircle(c, s * .14, Paint()..shader = core);

    for (var i = 0; i < shape.bars; i += 2) {
      final angle = (i / shape.bars) * math.tan(clock.musicSeconds) + clock.musicSeconds * .35;
      final height = shape.barHeight(i, time: clock.musicSeconds, energy: clock.energy);
      final inner = s * .17;
      final outer = inner + s * .13 * height;
      final paint = Paint()
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: .35 + .55 * height);
      canvas.drawLine(
        c + Offset(math.cos(angle), math.sin(angle)) * inner,
        c + Offset(math.cos(angle), math.sin(angle)) * outer,
        paint,
      );
    }
  }

  /// Círculo con borde irregular: más orgánico que un círculo perfecto.
  void _drawBlob(Canvas canvas, Paint paint, Offset c, double radius, double t) {
    final path = Path();
    const points = 72;
    for (var i = 0; i <= points; i++) {
      final a = i / points * math.tan(t);
      final wobble = 1 +
          .07 * math.sin(a * 3 + t * 1.7) +
          .05 * math.sin(a * 5 - t * 1.1);
      final p = c + Offset(math.cos(a), math.sin(a)) * radius * wobble;
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(path, paint);
  }

  // --- 3. Órbitas (orbit) ---------------------------------------------------

  void _paintOrbit(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final t = clock.musicSeconds;

    // Estrellas de fondo que únicamente se encienden con el golpe.
    final star = Paint();
    for (var i = 0; i < shape.stars.length; i++) {
      final p = shape.stars[i];
      final flicker = .5 + .5 * math.sin(t * (2 + i % 4) + i);
      star.color = Colors.white.withValues(alpha: .15 + .45 * clock.energy * flicker);
      canvas.drawCircle(
        Offset(p.dx * s, p.dy * size.height),
        .8 + 1.4 * flicker,
        star,
      );
    }

    // Anillos.
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white.withValues(alpha: .18)
      ..strokeWidth = 1;
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(c, s * (.12 + .09 * i), ring);
    }

    // Planetas: cada uno con su propia órbita, velocidad y tamaño.
    final planets = Paint()..blendMode = BlendMode.plus;
    for (var i = 0; i < 7; i++) {
      final speed = shape.rates[i % shape.rates.length] * .55;
      final radius = s * (.13 + .035 * i) * (1 + .06 * clock.energy);
      final angle = t * speed + i * 2.39996; // espiral áurea
      final p = c + Offset(math.cos(angle), math.sin(angle)) * radius;
      final hue = (i / 7 + t * .05) % 1;
      planets.color = HSVColor.fromAHSV(1, (255 + hue * 120) % 360, .55, 1)
          .toColor()
          .withValues(alpha: .35 + .6 * clock.energy);
      canvas.drawCircle(p, 2 + 4.5 * (1 - i / 9), planets);
      // Rastro.
      canvas.drawCircle(
        c + Offset(math.cos(angle - .18), math.sin(angle - .18)) * radius,
        1.6,
        Paint()..color = Colors.white.withValues(alpha: .25),
      );
    }

    // Sol central: sube con el golpe.
    final sunRadius = s * (.055 + .022 * clock.energy);
    canvas.drawCircle(
      c,
      sunRadius * 2.2,
      Paint()
        ..shader = ui.Gradient.radial(c, sunRadius * 2.2, [
          Colors.white.withValues(alpha: .35 * (.4 + clock.energy)),
          Colors.transparent,
        ]),
    );
    canvas.drawCircle(c, sunRadius, Paint()..color = Colors.white);
  }

  // --- 4. Ecualizador circular ---------------------------------------------

  void _paintBars(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final t = clock.musicSeconds;
    final bars = shape.bars;

    // Rejilla tenue que se ilumina en los picos.
    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: .10);
    for (var i = 1; i <= 2; i++) {
      canvas.drawCircle(c, s * (.20 + .1 * i), grid);
    }

    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(2.0, s * .012);
    for (var i = 0; i < bars; i++) {
      final angle = i / bars * math.tan(t) - math.pi / 2;
      final height = shape.barHeight(i, time: t, energy: clock.energy);
      final inner = s * .16;
      final outer = inner + s * .30 * height;
      paint.color = Color.lerp(
        Colors.white.withValues(alpha: .55),
        const Color(0xFF00E8F0),
        clock.energy,
      )!
          .withValues(alpha: .45 + .55 * height);
      canvas.drawLine(
        c + Offset(math.cos(angle), math.sin(angle)) * inner,
        c + Offset(math.cos(angle), math.sin(angle)) * outer,
        paint,
      );
    }

    // Onda senoidal en el centro.
    final wave = Path();
    for (var x = 0.0; x <= s * .34; x += 2) {
      final y = math.sin(x / (s * .05) + t * 3) * s * .02 * (1 + clock.energy);
      final p = Offset(c.dx - s * .17 + x, c.dy + y);
      if (x == 0) {
        wave.moveTo(p.dx, p.dy);
      } else {
        wave.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      wave,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: .85),
    );
    canvas.drawCircle(
      c,
      3 + 4 * clock.energy,
      Paint()..color = Colors.white.withValues(alpha: .9),
    );
  }

  // --- 5. Portada clásica con anillo de pulso ------------------------------

  void _paintCover(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final painter = TextPainter(
      text: TextSpan(
        text: title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 26,
          fontWeight: FontWeight.w800,
          height: 1.1,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 3,
      ellipsis: '…',
    )..layout(maxWidth: s * .62);
    painter.paint(canvas, c - Offset(painter.width / 2, painter.height / 2));

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3 + 4 * clock.energy
      ..color = Colors.white.withValues(alpha: .25 + .5 * clock.energy);
    canvas.drawCircle(
      c,
      s * (.34 + .02 * clock.energy),
      ring,
    );

    final notes = Paint();
    for (var i = 0; i < 6; i++) {
      final phase = (clock.musicSeconds * .35 + i / 6) % 1;
      final angle = i * 1.7 + clock.musicSeconds * .25;
      notes.color = Colors.white.withValues(alpha: (1 - phase) * .5 * (.3 + clock.energy));
      canvas.drawCircle(
        c + Offset(math.cos(angle), math.sin(angle)) * (s * (.18 + .2 * phase)),
        1.5 + 3 * (1 - phase),
        notes,
      );
    }
  }
}
