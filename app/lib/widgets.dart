import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'i18n.dart';
import 'theme.dart';

// ---------------- logo ----------------
/// HopHop logo "Ride Pair": the yellow passenger dot hops in beside the white rider dot.
/// [t] runs 0→1 for the animation; 1 = final logo.
class LogoPainter extends CustomPainter {
  final double t;
  final Color bg;
  final bool tile;
  LogoPainter({this.t = 1, this.bg = C.brand, this.tile = true});

  double _seg(double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 120;
    canvas.save();
    canvas.scale(s);
    if (tile) {
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 120, 120), const Radius.circular(28)), Paint()..color = bg);
    }
    final white = Paint()..color = Colors.white;
    final road = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(14, 92), const Offset(106, 92), road);

    // rider arrives from the right
    final riderIn = Curves.easeOutCubic.transform(_seg(0, 0.18));
    final squash = t > 0.5 && t < 0.6 ? math.sin((t - 0.5) / 0.1 * math.pi) * 0.08 : 0.0;
    canvas.save();
    canvas.translate(82 + (1 - riderIn) * 60, 85);
    canvas.scale(1 + squash, 1 - squash);
    canvas.drawCircle(const Offset(0, -17), 17, white..color = Colors.white.withValues(alpha: riderIn));
    canvas.restore();

    // passenger hops in on an arc
    final hop = _seg(0.18, 0.46);
    if (hop > 0) {
      final x = -40 + (52 + 40) * hop; // from x=-40 to 52
      final y = 72 - math.sin(hop * math.pi) * 52;
      final trail = Paint()
        ..color = C.yellow.withValues(alpha: 0.8 * (1 - _seg(0.6, 0.8)) + (t >= 1 ? 0.8 : 0))
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      // final logo trail
      final path = Path()
        ..moveTo(16, 72)
        ..quadraticBezierTo(26, 30, 42, 58);
      _dashed(canvas, path, trail);
      canvas.drawCircle(Offset(x, y), 13, Paint()..color = C.yellow);
    }
    // speed lines
    final sp = _seg(0.5, 0.62);
    if (sp > 0) {
      final p = Paint()
        ..color = Colors.white.withValues(alpha: 0.45 * sp)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(10 + (1 - sp) * 8, 62), const Offset(24, 62), p);
      canvas.drawLine(Offset(14 + (1 - sp) * 8, 80), const Offset(30, 80), p);
    }
    canvas.restore();
  }

  void _dashed(Canvas canvas, Path path, Paint paint) {
    for (final m in path.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + 2, m.length)), paint);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(LogoPainter old) => old.t != t || old.bg != bg;
}

class HopLogo extends StatelessWidget {
  final double size;
  final Color bg;
  const HopLogo({super.key, this.size = 40, this.bg = C.brand});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: LogoPainter(bg: bg));
}

class Wordmark extends StatelessWidget {
  final double size;
  final bool onDark;
  const Wordmark({super.key, this.size = 38, this.onDark = false});
  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(children: [
          TextSpan(text: 'Hop', style: TextStyle(color: onDark ? Colors.white : C.ink)),
          TextSpan(text: 'Hop', style: TextStyle(color: onDark ? C.yellow : C.green)),
        ]),
        style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, letterSpacing: -1),
      );
}

// ---------------- small pieces ----------------
class Avatar extends StatelessWidget {
  final String? photo;
  final String name;
  final double size;
  /// Shows the green verified badge (driver with all documents approved).
  final bool verified;
  const Avatar({super.key, this.photo, required this.name, this.size = 44, this.verified = false});
  static const _colors = [
    [Color(0xFFDBEAFE), Color(0xFF1E3A8A)],
    [Color(0xFFFCE7F3), Color(0xFF9D174D)],
    [Color(0xFFFEF3C7), Color(0xFF92400E)],
    [Color(0xFFDCFCE7), Color(0xFF166534)],
    [Color(0xFFEDE9FE), Color(0xFF5B21B6)],
  ];
  @override
  Widget build(BuildContext context) {
    final pic = _pic();
    if (!verified) return pic;
    final b = (size * 0.38).clamp(16.0, 30.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        pic,
        Positioned(
          right: -b * 0.12,
          bottom: -b * 0.12,
          child: Container(
            padding: const EdgeInsets.all(1.5),
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: VerifiedBadge(size: b),
          ),
        ),
      ]),
    );
  }

  Widget _pic() {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final init = parts.isEmpty ? '?' : (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
    final c = _colors[name.hashCode.abs() % _colors.length];
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c[0], shape: BoxShape.circle),
      child: Text(init, style: TextStyle(color: c[1], fontWeight: FontWeight.w700, fontSize: size * 0.36)),
    );
    if (photo == null || photo!.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(
        Api.fileUrl(photo!),
        headers: Api.imageHeaders,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

/// Green scalloped "verified" seal with a white tick.
class VerifiedBadge extends StatelessWidget {
  final double size;
  const VerifiedBadge({super.key, this.size = 18});
  @override
  Widget build(BuildContext context) => Semantics(label: t('Verified'), child: CustomPaint(size: Size.square(size), painter: _SealPainter()));
}

class _SealPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height / 2);
    final r = s.width / 2;
    final path = Path();
    for (var i = 0; i <= 240; i++) {
      final a = 2 * math.pi * i / 240;
      final rr = r * (0.88 + 0.1 * math.cos(8 * a));
      final p = Offset(c.dx + rr * math.sin(a), c.dy - rr * math.cos(a));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = C.brand);
    final tick = Path()
      ..moveTo(s.width * 0.30, s.height * 0.51)
      ..lineTo(s.width * 0.44, s.height * 0.64)
      ..lineTo(s.width * 0.70, s.height * 0.37);
    canvas.drawPath(
      tick,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = s.width * 0.11
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SealPainter old) => false;
}

/// "Never cancels" / "Often cancels" chip. level: new, never, rarely, sometimes, often.
class RelBadge extends StatelessWidget {
  final String? level;
  final bool driver;
  const RelBadge(this.level, {super.key, this.driver = true});
  @override
  Widget build(BuildContext context) {
    final l = level ?? 'new';
    final (String text, Color bg, Color fg) = switch (l) {
      'never' => ('Never cancels', C.mint, C.green),
      'rarely' => ('Rarely cancels', C.mint, C.green),
      'sometimes' => ('Sometimes cancels', C.amberBg, C.amber),
      'often' => (driver ? 'Often cancels rides' : 'Often cancels bookings', const Color(0xFFFEF2F2), const Color(0xFFB91C1C)),
      _ => ('Not enough rides yet', const Color(0xFFF1F5F4), C.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (l == 'often') ...[Icon(Icons.warning_amber_rounded, size: 13, color: fg), const SizedBox(width: 3)],
        Text(t(text), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
      ]),
    );
  }
}

class AuthImage extends StatelessWidget {
  final String url;
  final double? height;
  final BoxFit fit;
  const AuthImage(this.url, {super.key, this.height, this.fit = BoxFit.cover});
  @override
  Widget build(BuildContext context) => Image.network(
        Api.fileUrl(url),
        headers: Api.imageHeaders,
        height: height,
        width: double.infinity,
        fit: fit,
        errorBuilder: (_, __, ___) => Container(height: height ?? 120, color: const Color(0xFFE2E8F0), alignment: Alignment.center, child: Text(t('Could not load'))),
      );
}

class CardBox extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final Color? border;
  final VoidCallback? onTap;
  const CardBox({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color = Colors.white, this.border, this.onTap});
  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border ?? const Color(0xFFEAEFEC)),
        boxShadow: const [BoxShadow(color: Color(0x0F0F172A), blurRadius: 2, offset: Offset(0, 1))],
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(18), onTap: onTap, child: box));
  }
}

class Pill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color bg;
  final Color fg;
  const Pill(this.text, {super.key, this.icon, this.bg = C.mint, this.fg = C.green});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
          Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg)),
        ]),
      );
}

class SelectChip extends StatelessWidget {
  final String label;
  final bool on;
  final IconData? icon;
  final VoidCallback? onTap;
  const SelectChip(this.label, {super.key, this.on = false, this.icon, this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: on ? C.mint : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: on ? C.brand : C.field),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 16, color: on ? C.green : C.muted), const SizedBox(width: 6)],
            Text(label, style: TextStyle(fontSize: 13, fontWeight: on ? FontWeight.w700 : FontWeight.w400, color: on ? C.green : C.ink)),
          ]),
        ),
      );
}

class Stars extends StatelessWidget {
  final num? rating;
  final int count;
  final double size;
  const Stars({super.key, this.rating, this.count = 0, this.size = 14});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.star_rounded, size: size + 2, color: const Color(0xFFF59E0B)),
        const SizedBox(width: 2),
        Text(rating == null ? t('New') : '$rating${count > 0 ? ' · $count' : ''}', style: TextStyle(fontSize: size - 1, color: C.muted)),
      ]);
}

/// Start → end line with dots, used on ride cards.
class RouteLine extends StatelessWidget {
  final String fromTime;
  final String? toTime;
  final String from;
  final String to;
  const RouteLine({super.key, required this.fromTime, this.toTime, required this.from, required this.to});
  @override
  Widget build(BuildContext context) {
    const dot = BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.fromBorderSide(BorderSide(color: C.brand, width: 2.5)));
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 48,
          child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(fromTime, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            Text(toTime ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(children: [
            Container(width: 10, height: 10, decoration: dot),
            Expanded(child: Container(width: 2.5, color: const Color(0xFFCDE9DC))),
            Container(width: 10, height: 10, decoration: dot.copyWith(color: C.brand)),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(from, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 18),
            Text(to, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
          ]),
        ),
      ]),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
          if (trailing != null) trailing!,
        ]),
      );
}

class FieldLabel extends StatelessWidget {
  final String text;
  const FieldLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: 6, top: 4), child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)));
}

class InfoBox extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color bg;
  final Color fg;
  const InfoBox(this.text, {super.key, this.icon = Icons.info_outline, this.bg = const Color(0xFFEFF6FF), this.fg = const Color(0xFF1E3A8A)});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(fontSize: 12.5, color: fg))),
        ]),
      );
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator(color: C.brand)));
}

class ErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const ErrorView(this.error, {super.key, required this.onRetry});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_rounded, size: 48, color: C.faint),
            const SizedBox(height: 12),
            Text(t(error.toString()), textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, style: OutlinedButton.styleFrom(minimumSize: const Size(140, 44)), child: Text(t('Try again'))),
          ]),
        ),
      );
}

class EmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;
  const EmptyView({super.key, required this.icon, required this.title, this.body, this.action});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 84,
              height: 84,
              decoration: const BoxDecoration(color: C.mint, shape: BoxShape.circle),
              child: Icon(icon, size: 40, color: C.green),
            ),
            const SizedBox(height: 14),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            if (body != null) ...[const SizedBox(height: 6), Text(body!, textAlign: TextAlign.center, style: const TextStyle(color: C.muted))],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ]),
        ),
      );
}

/// Simple loader for a screen: shows loading, error with retry, or the content.
class Loader<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;
  const Loader({super.key, required this.load, required this.builder});
  @override
  State<Loader<T>> createState() => LoaderState<T>();
}

class LoaderState<T> extends State<Loader<T>> {
  T? data;
  Object? error;
  bool busy = true;
  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    setState(() {
      busy = data == null;
      error = null;
    });
    try {
      final d = await widget.load();
      if (mounted) setState(() => data = d);
    } catch (e) {
      if (mounted) setState(() => error = e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (busy && data == null) return const LoadingView();
    if (error != null && data == null) return ErrorView(error!, onRetry: reload);
    return widget.builder(context, data as T, reload);
  }
}

// ---------------- helpers ----------------
void toast(BuildContext context, Object msg, {bool error = false}) {
  final text = msg is ApiError ? msg.message : msg.toString();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t(text)), backgroundColor: error ? C.red : C.ink));
}

/// Runs [fn], shows the server's message if it fails. Returns true on success.
Future<bool> act(BuildContext context, Future<void> Function() fn) async {
  try {
    await fn();
    return true;
  } catch (e) {
    if (context.mounted) toast(context, e, error: true);
    return false;
  }
}

Future<bool> confirm(BuildContext context, String title, String body, {String ok = 'Yes', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(t(title)),
      content: Text(t(body)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('No'))),
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t(ok), style: TextStyle(color: danger ? C.red : C.green, fontWeight: FontWeight.w700))),
      ],
    ),
  );
  return r == true;
}

Future<String?> askText(BuildContext context, String title, {String hint = '', int maxLines = 3}) async {
  final ctl = TextEditingController();
  final r = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(t(title)),
      content: TextField(controller: ctl, maxLines: maxLines, decoration: InputDecoration(hintText: t(hint))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(t('Cancel'))),
        TextButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: Text(t('OK'))),
      ],
    ),
  );
  return (r == null || r.isEmpty) ? null : r;
}

/// Picks a photo (camera or gallery), made small enough for the server. Returns base64.
Future<String?> pickPhotoBase64(BuildContext context, {bool allowCamera = true}) async {
  ImageSource? src = ImageSource.gallery;
  if (allowCamera) {
    src = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: Text(t('Take a photo')), onTap: () => Navigator.pop(c, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: Text(t('Choose from gallery')), onTap: () => Navigator.pop(c, ImageSource.gallery)),
        ]),
      ),
    );
    if (src == null) return null;
  }
  final x = await ImagePicker().pickImage(source: src, maxWidth: 1400, maxHeight: 1400, imageQuality: 72);
  if (x == null) return null;
  var bytes = await x.readAsBytes();
  if (bytes.length > 500000) {
    final y = await ImagePicker().pickImage(source: src, maxWidth: 1000, maxHeight: 1000, imageQuality: 55);
    if (y == null) return null;
    bytes = await y.readAsBytes();
  }
  return base64Encode(bytes);
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String ymd(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime parseYmd(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

DateTime nowIndia() => DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
String todayYmd() => ymd(nowIndia());

/// "Wed, 3 Dec" (or Today / Tomorrow).
String niceDate(String? s, {bool relative = true}) {
  if (s == null || s.isEmpty) return '';
  final d = parseYmd(s);
  final today = parseYmd(todayYmd());
  final diff = d.difference(today).inDays;
  final base = '${t(_days[d.weekday - 1])}, ${d.day} ${t(_months[d.month - 1])}';
  if (!relative) return base;
  if (diff == 0) return '${t('Today')}, ${d.day} ${t(_months[d.month - 1])}';
  if (diff == 1) return '${t('Tomorrow')}, ${d.day} ${t(_months[d.month - 1])}';
  return base;
}

String niceTime(String? hhmm) {
  if (hhmm == null || hhmm.length < 4) return '';
  final p = hhmm.split(':').map(int.parse).toList();
  final h = p[0] % 12 == 0 ? 12 : p[0] % 12;
  return '$h:${p[1].toString().padLeft(2, '0')} ${p[0] < 12 ? 'AM' : 'PM'}';
}

String daysLabel(String? days) {
  if (days == null || days.length != 7) return '';
  if (days == '1111100') return t('Mon–Fri');
  if (days == '1111110') return t('Mon–Sat');
  if (days == '1111111') return t('Every day');
  final out = <String>[];
  for (var i = 0; i < 7; i++) {
    if (days[i] == '1') out.add(t(_days[i]));
  }
  return out.join(', ');
}

String rupees(num n) {
  final s = n.round().toString();
  if (s.length <= 3) return '₹$s';
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '₹${parts.join(',')},$last3';
}

String shortPlace(String? s) => (s ?? '').split(',').first.trim();

String timeAgo(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return '';
  final m = DateTime.now().toUtc().difference(d.toUtc()).inMinutes;
  if (m < 1) return t('just now');
  if (m < 60) return '$m ${t('min ago')}';
  if (m < 1440) return '${m ~/ 60} ${t('h ago')}';
  final local = d.toUtc().add(const Duration(hours: 5, minutes: 30));
  return '${local.day} ${t(_months[local.month - 1])}';
}

String clock(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return '';
  final l = d.toUtc().add(const Duration(hours: 5, minutes: 30));
  return niceTime('${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}');
}
