import 'dart:math' as math;

import 'package:flutter/material.dart';

const eliteLogoNavy = Color(0xFF0B1F33);
const eliteLogoGreen = Color(0xFF39FF14);

/// Logo de EliteTrack dibujado en vector, con la animación de carga aprobada:
/// el anillo se dibuja girando, entran satélites y antenas, las barras de la E
/// y cae la T verde. [progress] va de 0 (vacío) a 1 (logo completo);
/// [spin] agrega giro al anillo mientras se espera al servidor.
class EliteLogoPainter extends CustomPainter {
  final double progress;
  final double spin;

  EliteLogoPainter({required this.progress, this.spin = 0});

  // Línea de tiempo del prototipo (fracciones de la animación completa).
  static double _seg(double t, double a, double b) =>
      ((t - a) / (b - a)).clamp(0.0, 1.0);
  static final _ease = Cubic(.2, .7, .2, 1);

  static const _cx = 980.0, _cy = 952.0, _r = 365.0;
  static const _viewMin = 400.0, _viewSize = 1160.0;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress * 0.78; // el logo queda completo en el 78 % del ciclo
    canvas.save();
    final scale = size.shortestSide / _viewSize;
    canvas.scale(scale);
    canvas.translate(-_viewMin, -372.0);

    final white = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.butt;

    // 1. Anillo en 4 arcos, dibujándose mientras gira.
    final ringP = _ease.transform(_seg(t, 0, .30));
    final rot = -270 * (1 - _ease.transform(_seg(t, 0, .34))) + spin * 360;
    canvas.save();
    canvas.translate(_cx, _cy);
    canvas.rotate(rot * math.pi / 180);
    final rect = Rect.fromCircle(center: Offset.zero, radius: _r);
    white.strokeWidth = 70;
    if (ringP > 0) {
      for (final start in [-38.0, 52.0, 142.0, 232.0]) {
        canvas.drawArc(rect, start * math.pi / 180,
            76 * ringP * math.pi / 180, false, white);
      }
    }
    canvas.restore();

    // 2. Antenas (pastillas diagonales).
    final pillP = _ease.transform(_seg(t, .34, .46));
    if (pillP > 0) {
      final pill = Paint()
        ..color = Colors.white.withValues(alpha: pillP)
        ..strokeWidth = 56
        ..strokeCap = StrokeCap.round;
      for (final p in [
        [const Offset(1228, 700), const Offset(1305, 623)],
        [const Offset(655, 1290), const Offset(732, 1213)],
      ]) {
        final c = (p[0] + p[1]) / 2;
        canvas.drawLine(c + (p[0] - c) * pillP, c + (p[1] - c) * pillP, pill);
      }
    }

    // 3. Satélites.
    final satP = _ease.transform(_seg(t, .30, .46));
    if (satP > 0) {
      _satellite(canvas, const Offset(601, 586), 45, satP);
      _satellite(canvas, const Offset(1359, 1318), 225, satP);
    }

    // 4. T verde (cae con rebote) y barras de la E (entran desde la izquierda).
    final teeIn = _ease.transform(_seg(t, .52, .64));
    final teeSettle = _seg(t, .64, .70);
    if (teeIn > 0) {
      final dy = teeSettle > 0 ? 14 * (1 - teeSettle) : -220 * (1 - teeIn) + 14 * teeIn;
      final tee = Path()
        ..moveTo(816, 802)
        ..lineTo(1238, 802)
        ..lineTo(1238, 870)
        ..lineTo(1070, 870)
        ..lineTo(1070, 1116)
        ..lineTo(987, 1116)
        ..lineTo(987, 870)
        ..lineTo(816, 870)
        ..close();
      canvas.save();
      canvas.translate(0, dy);
      canvas.drawPath(tee, Paint()..color = eliteLogoGreen.withValues(alpha: teeIn.clamp(0, 1)));
      canvas.restore();
    }
    final bars = [
      (0.0, [const Offset(739, 859), const Offset(999, 859)], 56.0),
      (.02, [const Offset(733, 953), const Offset(904, 953)], 54.0),
      (.02, [const Offset(976, 953), const Offset(999, 953)], 54.0),
      (.04, [const Offset(739, 1067), const Offset(999, 1067)], 56.0),
    ];
    for (final (delay, line, width) in bars) {
      final p = _ease.transform(_seg(t, .44 + delay, .58 + delay));
      if (p <= 0) continue;
      final dx = -260 * (1 - p);
      canvas.drawLine(
        line[0].translate(dx, 0),
        line[1].translate(dx, 0),
        Paint()
          ..color = Colors.white.withValues(alpha: p)
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();
  }

  void _satellite(Canvas canvas, Offset center, double angle, double p) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle * math.pi / 180);
    canvas.translate(-220 * (1 - p), 0);
    canvas.scale(.6 + .4 * p);
    final color = Colors.white.withValues(alpha: p);
    canvas.drawRect(
      const Rect.fromLTWH(-106, -86, 213, 173),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 34,
    );
    final fill = Paint()..color = color;
    for (final o in const [Offset(-52, -48), Offset(10, -48), Offset(-52, 8), Offset(10, 8)]) {
      canvas.drawRect(o & const Size(40, 40), fill);
    }
    canvas.drawLine(
      const Offset(123, 0),
      const Offset(180, 0),
      Paint()
        ..color = color
        ..strokeWidth = 44
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(EliteLogoPainter old) =>
      old.progress != progress || old.spin != spin;
}

/// Logo completo, sin animación (login y otros lugares).
class EliteLogo extends StatelessWidget {
  final double size;
  const EliteLogo({super.key, this.size = 120});

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: EliteLogoPainter(progress: 1)),
      );
}

/// Nombre "EliteTrack" con "Track" en verde.
class EliteWordmark extends StatelessWidget {
  final double fontSize;
  final Color color;
  const EliteWordmark({super.key, this.fontSize = 34, this.color = Colors.white});

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(children: [
          const TextSpan(text: 'Elite'),
          TextSpan(text: 'Track', style: TextStyle(color: color == Colors.white ? eliteLogoGreen : const Color(0xFF1E8C0A))),
        ]),
        style: TextStyle(
          fontFamily: 'SpaceGrotesk',
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: color,
          height: 1,
        ),
      );
}
