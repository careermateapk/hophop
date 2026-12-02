import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../i18n.dart';

/// Festival themes switched on from the Admin app (Promote → Festival themes).
class FestivalStyle {
  final String key;
  final String name;
  final String emoji;
  final String greeting;
  final String line1;
  final String line2;
  final List<Color> bg; // header background, top → bottom
  final Color text; // greeting / headline on the header
  final Color greet;
  final List<Color> line2Colors;
  final Color accent; // Search button, card border
  final bool dark;
  final String strip;
  final Color stripBg;
  final Color stripFg;
  const FestivalStyle({
    required this.key,
    required this.name,
    required this.emoji,
    required this.greeting,
    required this.line1,
    required this.line2,
    required this.bg,
    required this.text,
    required this.greet,
    required this.line2Colors,
    required this.accent,
    required this.dark,
    required this.strip,
    required this.stripBg,
    required this.stripFg,
  });
}

const festivals = <String, FestivalStyle>{
  'diwali': FestivalStyle(
    key: 'diwali', name: 'Diwali', emoji: '🪔', greeting: '✦  HAPPY DIWALI  ✦',
    line1: 'Going home for', line2: 'the festival of lights?',
    bg: [Color(0xFF7F1D1D), Color(0xFF450A0A), Color(0xFF1A0A0A)], text: Color(0xFFFEF3C7), greet: Color(0xFFFBBF24),
    line2Colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)], accent: Color(0xFFB45309), dark: true,
    strip: 'Diwali rides fill up fast. Book early!', stripBg: Color(0xFFFEF3C7), stripFg: Color(0xFF78350F),
  ),
  'holi': FestivalStyle(
    key: 'holi', name: 'Holi', emoji: '🎨', greeting: '✿  HAPPY HOLI  ✿',
    line1: 'Colour your', line2: 'journey home',
    bg: [Color(0xFFFDF2F8), Color(0xFFEEF2FF), Color(0xFFECFEFF)], text: Color(0xFF0F172A), greet: Color(0xFFBE185D),
    line2Colors: [Color(0xFFDB2777), Color(0xFF7C3AED), Color(0xFF0891B2)], accent: Color(0xFFBE185D), dark: false,
    strip: 'Play safe, ride together this Holi', stripBg: Color(0xFFFCE7F3), stripFg: Color(0xFF831843),
  ),
  'christmas': FestivalStyle(
    key: 'christmas', name: 'Christmas', emoji: '🎄', greeting: '❄  MERRY CHRISTMAS  ❄',
    line1: 'Home for the', line2: 'holidays?',
    bg: [Color(0xFF14532D), Color(0xFF0B2E1F), Color(0xFF0B1F17)], text: Colors.white, greet: Color(0xFFFCA5A5),
    line2Colors: [Color(0xFFFDE047), Color(0xFFFBBF24)], accent: Color(0xFFB91C1C), dark: true,
    strip: 'Share the ride, share the joy', stripBg: Color(0xFFFEF2F2), stripFg: Color(0xFF7F1D1D),
  ),
  'newyear': FestivalStyle(
    key: 'newyear', name: 'New Year', emoji: '🎆', greeting: '✦  HAPPY NEW YEAR  ✦',
    line1: 'New year,', line2: 'new journeys.',
    bg: [Color(0xFF1E1B4B), Color(0xFF111033), Color(0xFF0B0A1F)], text: Colors.white, greet: Color(0xFFC4B5FD),
    line2Colors: [Color(0xFFFDE68A), Color(0xFFF472B6)], accent: Color(0xFF6D28D9), dark: true,
    strip: 'Plan your first trip of the year', stripBg: Color(0xFFEDE9FE), stripFg: Color(0xFF4C1D95),
  ),
  'eid': FestivalStyle(
    key: 'eid', name: 'Eid', emoji: '🌙', greeting: '☾  EID MUBARAK  ☾',
    line1: 'Travel together', line2: 'this Eid',
    bg: [Color(0xFF065F46), Color(0xFF064E3B), Color(0xFF022C22)], text: Color(0xFFECFDF5), greet: Color(0xFFFDE68A),
    line2Colors: [Color(0xFFFDE68A), Color(0xFFFBBF24)], accent: Color(0xFF047857), dark: true,
    strip: 'Going home for Eid? Share the ride', stripBg: Color(0xFFECFDF5), stripFg: Color(0xFF064E3B),
  ),
  'independence': FestivalStyle(
    key: 'independence', name: 'Independence Day', emoji: '🇮🇳', greeting: 'HAPPY INDEPENDENCE DAY',
    line1: 'Freedom to', line2: 'ride together',
    bg: [Color(0xFFFFEDD5), Color(0xFFFFFFFF), Color(0xFFDCFCE7)], text: Color(0xFF0F172A), greet: Color(0xFFC2410C),
    line2Colors: [Color(0xFFEA580C), Color(0xFF1D4ED8), Color(0xFF15803D)], accent: Color(0xFFEA580C), dark: false,
    strip: 'Long weekend? Share the ride', stripBg: Color(0xFFFFEDD5), stripFg: Color(0xFF7C2D12),
  ),
};

/// The decorated header background: gradient + festival effects (lights, diyas, snow…).
class FestiveBackground extends StatefulWidget {
  final FestivalStyle style;
  final bool animate;
  const FestiveBackground({super.key, required this.style, this.animate = true});
  @override
  State<FestiveBackground> createState() => _FestiveBackgroundState();
}

class _FestiveBackgroundState extends State<FestiveBackground> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(seconds: 12));

  @override
  void initState() {
    super.initState();
    if (widget.animate) a.repeat();
  }

  @override
  void didUpdateWidget(FestiveBackground old) {
    super.didUpdateWidget(old);
    if (widget.animate && !a.isAnimating) a.repeat();
    if (!widget.animate && a.isAnimating) a.stop();
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.style;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: s.key == 'diwali'
            ? null
            : LinearGradient(colors: s.bg, begin: Alignment.topCenter, end: Alignment.bottomCenter),
      ),
      child: Container(
        decoration: s.key == 'diwali'
            ? BoxDecoration(gradient: RadialGradient(colors: s.bg, center: const Alignment(0, -1.1), radius: 1.4))
            : null,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: a,
            builder: (_, __) => CustomPaint(painter: _FestivePainter(s.key, widget.animate ? a.value : 0.3), size: Size.infinite),
          ),
        ),
      ),
    );
  }
}

class _FestivePainter extends CustomPainter {
  final String key;
  final double t; // 0..1, loops
  _FestivePainter(this.key, this.t);

  static final _rnd = math.Random(7);
  static final List<List<double>> _pts = List.generate(60, (_) => [_rnd.nextDouble(), _rnd.nextDouble(), _rnd.nextDouble(), _rnd.nextDouble()]);

  double _tw(int i, [double speed = 3]) => 0.5 + 0.5 * math.sin((t * speed * 2 * math.pi) + i * 1.7);

  void _lights(Canvas c, Size s, List<Color> colors, {double y = 6}) {
    final wire = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()..moveTo(0, y);
    const seg = 4;
    for (var i = 0; i < seg; i++) {
      final x0 = s.width * i / seg, x1 = s.width * (i + 1) / seg;
      path.quadraticBezierTo((x0 + x1) / 2, y + 22, x1, y);
    }
    c.drawPath(path, wire);
    const n = 15;
    for (var i = 0; i < n; i++) {
      final x = 8 + (s.width - 16) * i / (n - 1);
      final f = (x / (s.width / seg)) % 1;
      final yy = y + 22 * 4 * f * (1 - f) * 0.5 + 6;
      final col = colors[i % colors.length];
      final on = 0.45 + 0.55 * _tw(i, 2);
      c.drawCircle(Offset(x, yy), 9, Paint()..color = col.withValues(alpha: 0.28 * on)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      c.drawOval(Rect.fromCenter(center: Offset(x, yy), width: 7, height: 10), Paint()..color = Color.lerp(col.withValues(alpha: 0.5), col, on)!);
    }
  }

  void _sparkles(Canvas c, Size s, Color col, int n) {
    for (var i = 0; i < n; i++) {
      final p = _pts[i];
      final a = _tw(i, 1.5);
      c.drawCircle(Offset(p[0] * s.width, p[1] * s.height), 1 + p[2] * 1.8, Paint()..color = col.withValues(alpha: 0.25 + 0.75 * a));
    }
  }

  void _diya(Canvas c, Offset o, double k, int i) {
    final flick = 0.85 + 0.15 * math.sin(t * 2 * math.pi * 9 + i);
    c.drawCircle(o.translate(0, -12 * k), 16 * k * flick, Paint()..color = const Color(0xFFF59E0B).withValues(alpha: 0.35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    final flame = Path()
      ..moveTo(o.dx, o.dy - 22 * k * flick)
      ..quadraticBezierTo(o.dx + 6 * k, o.dy - 10 * k, o.dx, o.dy - 4 * k)
      ..quadraticBezierTo(o.dx - 6 * k, o.dy - 10 * k, o.dx, o.dy - 22 * k * flick);
    c.drawPath(flame, Paint()..color = const Color(0xFFFDE68A));
    final bowl = Path()
      ..moveTo(o.dx - 20 * k, o.dy - 4 * k)
      ..quadraticBezierTo(o.dx, o.dy + 20 * k, o.dx + 20 * k, o.dy - 4 * k)
      ..close();
    c.drawPath(bowl, Paint()..color = const Color(0xFFB45309));
    c.drawLine(Offset(o.dx - 20 * k, o.dy - 4 * k), Offset(o.dx + 20 * k, o.dy - 4 * k), Paint()..color = const Color(0xFFFCD34D)..strokeWidth = 2 * k);
  }

  void _rangoli(Canvas c, Offset o, double r) {
    const cols = [Color(0xFFF59E0B), Color(0xFFDC2626), Color(0xFFF59E0B), Color(0xFFDB2777)];
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(t * 2 * math.pi * 0.25);
    for (var i = 0; i < 8; i++) {
      c.save();
      c.rotate(i * math.pi / 4);
      c.drawOval(Rect.fromCenter(center: Offset(0, -r * 0.5), width: r * 0.36, height: r * 0.9), Paint()..color = cols[i % 4].withValues(alpha: 0.32));
      c.restore();
    }
    c.drawCircle(Offset.zero, r * 0.22, Paint()..color = const Color(0xFFFDE047).withValues(alpha: 0.5));
    c.restore();
  }

  void _snow(Canvas c, Size s) {
    for (var i = 0; i < 45; i++) {
      final p = _pts[i];
      final y = ((p[1] + t * (0.6 + p[2])) % 1) * s.height;
      final x = p[0] * s.width + math.sin(t * 2 * math.pi * 2 + i) * 6;
      c.drawCircle(Offset(x, y), 1.4 + p[3] * 2.2, Paint()..color = Colors.white.withValues(alpha: 0.55 + 0.4 * p[2]));
    }
  }

  void _tree(Canvas c, Offset o, double k) {
    final g1 = Path()
      ..moveTo(o.dx, o.dy)
      ..lineTo(o.dx + 32 * k, o.dy + 50 * k)
      ..lineTo(o.dx - 32 * k, o.dy + 50 * k)
      ..close();
    final g2 = Path()
      ..moveTo(o.dx, o.dy + 22 * k)
      ..lineTo(o.dx + 40 * k, o.dy + 80 * k)
      ..lineTo(o.dx - 40 * k, o.dy + 80 * k)
      ..close();
    c.drawPath(g2, Paint()..color = const Color(0xFF15803D));
    c.drawPath(g1, Paint()..color = const Color(0xFF166534));
    c.drawRect(Rect.fromLTWH(o.dx - 6 * k, o.dy + 80 * k, 12 * k, 14 * k), Paint()..color = const Color(0xFF78350F));
    const cols = [Color(0xFFDC2626), Color(0xFFFBBF24), Color(0xFF60A5FA), Color(0xFFF472B6)];
    final balls = [Offset(-12, 40), Offset(14, 30), Offset(-20, 66), Offset(18, 60), Offset(0, 50)];
    for (var i = 0; i < balls.length; i++) {
      c.drawCircle(o + balls[i] * k, 3.6 * k, Paint()..color = cols[i % 4].withValues(alpha: 0.6 + 0.4 * _tw(i)));
    }
    _star(c, o.translate(0, -2 * k), 8 * k, const Color(0xFFFDE047));
  }

  void _star(Canvas c, Offset o, double r, Color col) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isEven ? r : r * 0.45;
      final a = -math.pi / 2 + i * math.pi / 5;
      final pt = Offset(o.dx + rr * math.cos(a), o.dy + rr * math.sin(a));
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    c.drawPath(p, Paint()..color = col);
  }

  void _blobs(Canvas c, Size s) {
    const cols = [Color(0xFFEC4899), Color(0xFF8B5CF6), Color(0xFFF59E0B), Color(0xFF10B981), Color(0xFF06B6D4)];
    const base = [Offset(0.05, 0.25), Offset(0.85, 0.1), Offset(0.6, 0.75), Offset(0.05, 0.85), Offset(0.95, 0.7)];
    for (var i = 0; i < 5; i++) {
      final dx = math.sin(t * 2 * math.pi + i) * 0.04, dy = math.cos(t * 2 * math.pi + i * 2) * 0.04;
      final o = Offset((base[i].dx + dx) * s.width, (base[i].dy + dy) * s.height);
      c.drawCircle(o, 70 + 10 * i % 30, Paint()..color = cols[i].withValues(alpha: 0.38)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 34));
    }
  }

  void _fireworks(Canvas c, Size s) {
    const cols = [Color(0xFFFDE68A), Color(0xFFF472B6), Color(0xFF93C5FD), Color(0xFFA7F3D0)];
    const centers = [Offset(0.78, 0.22), Offset(0.2, 0.15), Offset(0.6, 0.45)];
    for (var b = 0; b < 3; b++) {
      final ph = (t * 1.5 + b / 3) % 1;
      final r = 10 + ph * 55;
      final alpha = (1 - ph).clamp(0.0, 1.0);
      final o = Offset(centers[b].dx * s.width, centers[b].dy * s.height);
      for (var i = 0; i < 14; i++) {
        final a = i * 2 * math.pi / 14;
        final p = o + Offset(math.cos(a), math.sin(a)) * r;
        c.drawCircle(p, 2.2, Paint()..color = cols[(i + b) % 4].withValues(alpha: alpha));
        c.drawLine(o + Offset(math.cos(a), math.sin(a)) * (r * 0.6), p, Paint()..color = cols[(i + b) % 4].withValues(alpha: alpha * 0.4)..strokeWidth = 1.2);
      }
    }
  }

  void _moon(Canvas c, Offset o, double r) {
    c.drawCircle(o, r * 1.6, Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.15)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: o, radius: r)),
      Path()..addOval(Rect.fromCircle(center: o.translate(r * 0.45, -r * 0.2), radius: r * 0.85)),
    );
    c.drawPath(moon, Paint()..color = const Color(0xFFFDE68A));
  }

  void _lantern(Canvas c, Offset o, double k, int i) {
    final sway = math.sin(t * 2 * math.pi * 1.5 + i) * 0.08;
    c.save();
    c.translate(o.dx, 0);
    c.rotate(sway);
    c.drawLine(const Offset(0, 0), Offset(0, o.dy), Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.6)..strokeWidth = 1);
    final body = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, o.dy + 16 * k), width: 18 * k, height: 26 * k), Radius.circular(6 * k));
    c.drawCircle(Offset(0, o.dy + 16 * k), 18 * k, Paint()..color = const Color(0xFFFBBF24).withValues(alpha: 0.25 * (0.6 + 0.4 * _tw(i)))..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    c.drawRRect(body, Paint()..color = const Color(0xFFB45309));
    c.drawRRect(body.deflate(3 * k), Paint()..color = const Color(0xFFFDE68A).withValues(alpha: 0.7 + 0.3 * _tw(i)));
    c.restore();
  }

  void _tricolor(Canvas c, Size s) {
    const cols = [Color(0xFFFF9933), Color(0xFF138808)];
    for (var b = 0; b < 2; b++) {
      final p = Path();
      final y0 = b == 0 ? s.height * 0.08 : s.height * 0.9;
      p.moveTo(0, y0);
      for (double x = 0; x <= s.width; x += 8) {
        p.lineTo(x, y0 + math.sin(x / 40 + t * 2 * math.pi * 2 + b) * 6);
      }
      c.drawPath(p, Paint()..color = cols[b].withValues(alpha: 0.55)..style = PaintingStyle.stroke..strokeWidth = 10..strokeCap = StrokeCap.round);
    }
    // kites
    for (var i = 0; i < 3; i++) {
      final o = Offset(s.width * (0.62 + 0.13 * i), s.height * (0.22 + 0.12 * (i % 2)) + math.sin(t * 2 * math.pi + i) * 6);
      final k = Path()
        ..moveTo(o.dx, o.dy - 14)
        ..lineTo(o.dx + 11, o.dy)
        ..lineTo(o.dx, o.dy + 14)
        ..lineTo(o.dx - 11, o.dy)
        ..close();
      c.drawPath(k, Paint()..color = [const Color(0xFFFF9933), const Color(0xFF1D4ED8), const Color(0xFF138808)][i].withValues(alpha: 0.8));
    }
  }

  @override
  void paint(Canvas c, Size s) {
    switch (key) {
      case 'diwali':
        _sparkles(c, s, const Color(0xFFFDE68A), 28);
        _rangoli(c, Offset(s.width - 50, s.height * 0.62), 64);
        _lights(c, s, const [Color(0xFFFBBF24), Color(0xFFF97316), Color(0xFFFDE047), Color(0xFFFB7185)]);
        _diya(c, Offset(36, s.height - 30), 1, 0);
        _diya(c, Offset(84, s.height - 26), 0.8, 1);
        _diya(c, Offset(s.width - 120, s.height - 28), 0.9, 2);
      case 'christmas':
        _tree(c, Offset(s.width - 60, s.height * 0.42), 1);
        _lights(c, s, const [Color(0xFFEF4444), Color(0xFFFDE047), Color(0xFF22C55E), Color(0xFF60A5FA)]);
        _snow(c, s);
      case 'holi':
        _blobs(c, s);
      case 'newyear':
        _sparkles(c, s, Colors.white, 40);
        _fireworks(c, s);
      case 'eid':
        _sparkles(c, s, const Color(0xFFFDE68A), 30);
        _moon(c, Offset(s.width - 60, s.height * 0.32), 26);
        _lantern(c, Offset(s.width - 140, s.height * 0.28), 1, 0);
        _lantern(c, Offset(s.width - 20, s.height * 0.5), 0.8, 1);
      case 'independence':
        _tricolor(c, s);
    }
  }

  @override
  bool shouldRepaint(_FestivePainter o) => o.t != t || o.key != key;
}

/// Greeting + two-line headline shown on Home during a festival.
class FestiveHeadline extends StatelessWidget {
  final FestivalStyle style;
  final bool greeting;
  const FestiveHeadline(this.style, {super.key, this.greeting = true});
  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (greeting) Text(t(style.greeting), style: TextStyle(fontSize: 12.5, letterSpacing: 2.5, fontWeight: FontWeight.w700, color: style.greet)),
      const SizedBox(height: 4),
      Text(t(style.line1), style: TextStyle(fontFamily: 'serif', fontSize: 29, fontWeight: FontWeight.w700, height: 1.12, color: style.text)),
      ShaderMask(
        shaderCallback: (r) => LinearGradient(colors: style.line2Colors).createShader(r),
        child: Text(t(style.line2), style: const TextStyle(fontFamily: 'serif', fontSize: 29, fontWeight: FontWeight.w700, height: 1.12, color: Colors.white)),
      ),
    ]);
  }
}
