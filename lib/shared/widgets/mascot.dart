// Maskot SkripsiKita: "Lulu", burung hantu bertopi toga (dari kata "lulus").
// Digambar dengan CustomPainter agar tajam di semua ukuran dan tidak perlu
// aset gambar. Ekspresinya mengikuti kondisi pengguna (lihat MascotMood).

import 'dart:math' as math;

import 'package:flutter/material.dart';

enum MascotMood {
  /// Senang: mata tersenyum (^ ^).
  happy,

  /// Normal: mata bulat terbuka.
  idle,

  /// Lapar/mengantuk: belum ada check-in mood hari ini.
  sleepy,

  /// Peduli: mood pengguna sedang turun.
  caring,
}

class Mascot extends StatefulWidget {
  final double size;
  final MascotMood mood;
  final bool animate;
  final VoidCallback? onTap;

  const Mascot({
    super.key,
    this.size = 56,
    this.mood = MascotMood.idle,
    this.animate = true,
    this.onTap,
  });

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> with TickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _bob.repeat(reverse: true);
  }

  @override
  void dispose() {
    _bob.dispose();
    _hop.dispose();
    super.dispose();
  }

  void _handleTap() {
    _hop.forward(from: 0);
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Maskot Lulu',
      button: widget.onTap != null,
      child: GestureDetector(
        onTap: _handleTap,
        child: AnimatedBuilder(
          animation: Listenable.merge([_bob, _hop]),
          builder: (_, child) {
            final bob =
                Curves.easeInOut.transform(_bob.value) * widget.size * 0.04;
            final hop = math.sin(_hop.value * math.pi) * widget.size * 0.12;
            return Transform.translate(
                offset: Offset(0, bob - hop), child: child);
          },
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _OwlPainter(widget.mood),
          ),
        ),
      ),
    );
  }
}

class _OwlPainter extends CustomPainter {
  final MascotMood mood;
  _OwlPainter(this.mood);

  static const _bodyTop = Color(0xFF7C8CFF);
  static const _bodyBottom = Color(0xFF3B5BFE);
  static const _belly = Color(0xFFEEF1FF);
  static const _ink = Color(0xFF111827);
  static const _beak = Color(0xFFF59E0B);
  static const _cap = Color(0xFF1E293B);
  static const _blush = Color(0xFFFB7185);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    Offset p(double x, double y) => Offset(x * s, y * s);
    final fill = Paint()..isAntiAlias = true;

    // Kaki
    fill.color = _beak;
    canvas.drawOval(
        Rect.fromCenter(
            center: p(0.40, 0.95), width: s * 0.13, height: s * 0.07),
        fill);
    canvas.drawOval(
        Rect.fromCenter(
            center: p(0.60, 0.95), width: s * 0.13, height: s * 0.07),
        fill);

    // Jambul telinga
    final ears = Path()
      ..moveTo(0.20 * s, 0.40 * s)
      ..lineTo(0.17 * s, 0.20 * s)
      ..lineTo(0.36 * s, 0.30 * s)
      ..close()
      ..moveTo(0.80 * s, 0.40 * s)
      ..lineTo(0.83 * s, 0.20 * s)
      ..lineTo(0.64 * s, 0.30 * s)
      ..close();
    fill.color = _bodyTop;
    canvas.drawPath(ears, fill);

    // Badan
    final bodyRect = Rect.fromLTRB(0.14 * s, 0.24 * s, 0.86 * s, 0.97 * s);
    fill.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [_bodyTop, _bodyBottom],
    ).createShader(bodyRect);
    canvas.drawRRect(
        RRect.fromRectAndRadius(bodyRect, Radius.circular(s * 0.34)), fill);
    fill.shader = null;

    // Sayap
    fill.color = _bodyBottom;
    canvas.save();
    canvas.translate(0.15 * s, 0.66 * s);
    canvas.rotate(mood == MascotMood.happy ? -0.5 : 0.25);
    canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: s * 0.13, height: s * 0.28),
        fill);
    canvas.restore();
    canvas.save();
    canvas.translate(0.85 * s, 0.66 * s);
    canvas.rotate(mood == MascotMood.happy ? 0.5 : -0.25);
    canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: s * 0.13, height: s * 0.28),
        fill);
    canvas.restore();

    // Perut + motif bulu
    fill.color = _belly;
    canvas.drawOval(
        Rect.fromLTRB(0.29 * s, 0.56 * s, 0.71 * s, 0.94 * s), fill);
    final feather = Paint()
      ..color = _bodyTop.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.018
      ..strokeCap = StrokeCap.round;
    for (final c in [p(0.43, 0.70), p(0.57, 0.70), p(0.50, 0.80)]) {
      canvas.drawArc(
          Rect.fromCenter(center: c, width: s * 0.09, height: s * 0.07),
          0.3,
          2.5,
          false,
          feather);
    }

    // Area wajah
    fill.color = _belly;
    canvas.drawCircle(p(0.36, 0.47), s * 0.15, fill);
    canvas.drawCircle(p(0.64, 0.47), s * 0.15, fill);

    _drawEyes(canvas, s, p);

    // Pipi
    fill.color = _blush.withValues(alpha: 0.45);
    canvas.drawOval(
        Rect.fromCenter(
            center: p(0.25, 0.58), width: s * 0.09, height: s * 0.05),
        fill);
    canvas.drawOval(
        Rect.fromCenter(
            center: p(0.75, 0.58), width: s * 0.09, height: s * 0.05),
        fill);

    // Paruh
    fill.color = _beak;
    final beak = Path()
      ..moveTo(0.45 * s, 0.53 * s)
      ..quadraticBezierTo(0.50 * s, 0.50 * s, 0.55 * s, 0.53 * s)
      ..lineTo(0.50 * s, 0.62 * s)
      ..close();
    canvas.drawPath(beak, fill);

    _drawCap(canvas, s, p);

    if (mood == MascotMood.sleepy) {
      final tp = TextPainter(
        text: TextSpan(
          text: 'z',
          style: TextStyle(
              fontSize: s * 0.16, fontWeight: FontWeight.w800, color: _bodyTop),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, p(0.86, 0.24));
    }
  }

  void _drawEyes(Canvas canvas, double s, Offset Function(double, double) p) {
    final ink = Paint()..color = _ink;
    final stroke = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.035
      ..strokeCap = StrokeCap.round;
    final white = Paint()..color = Colors.white;
    for (final cx in [0.36, 0.64]) {
      final c = p(cx, 0.47);
      switch (mood) {
        case MascotMood.happy:
          canvas.drawArc(
              Rect.fromCenter(
                  center: c.translate(0, s * 0.02),
                  width: s * 0.13,
                  height: s * 0.11),
              math.pi,
              math.pi,
              false,
              stroke);
          break;
        case MascotMood.sleepy:
          canvas.drawArc(
              Rect.fromCenter(
                  center: c.translate(0, -s * 0.01),
                  width: s * 0.13,
                  height: s * 0.08),
              0.15,
              math.pi - 0.3,
              false,
              stroke);
          break;
        case MascotMood.idle:
        case MascotMood.caring:
          canvas.drawCircle(c, s * 0.075, ink);
          canvas.drawCircle(
              c.translate(s * 0.025, -s * 0.025), s * 0.025, white);
          break;
      }
    }
    if (mood == MascotMood.caring) {
      // Alis miring ke dalam: ekspresi peduli/khawatir.
      canvas.drawLine(
          p(0.27, 0.33), p(0.40, 0.30), stroke..strokeWidth = s * 0.028);
      canvas.drawLine(p(0.73, 0.33), p(0.60, 0.30), stroke);
    }
  }

  void _drawCap(Canvas canvas, double s, Offset Function(double, double) p) {
    final cap = Paint()..color = _cap;
    // Bagian bawah topi
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTRB(0.34 * s, 0.17 * s, 0.66 * s, 0.29 * s),
          Radius.circular(s * 0.03)),
      cap,
    );
    // Papan toga (belah ketupat)
    final board = Path()
      ..moveTo(0.50 * s, 0.04 * s)
      ..lineTo(0.86 * s, 0.15 * s)
      ..lineTo(0.50 * s, 0.25 * s)
      ..lineTo(0.14 * s, 0.15 * s)
      ..close();
    canvas.drawPath(board, cap);
    // Rumbai
    final tassel = Paint()
      ..color = _beak
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.022
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(p(0.50, 0.15), p(0.78, 0.19), tassel);
    canvas.drawLine(p(0.78, 0.19), p(0.79, 0.33), tassel);
    canvas.drawCircle(p(0.79, 0.35), s * 0.03, Paint()..color = _beak);
    canvas.drawCircle(p(0.50, 0.15), s * 0.025, Paint()..color = _beak);
  }

  @override
  bool shouldRepaint(covariant _OwlPainter old) => old.mood != mood;
}
