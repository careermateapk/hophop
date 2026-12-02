import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../theme.dart';

const adColors = <String, List<Color>>{
  'green': [Color(0xFF0E9F6E), Color(0xFF065F46)],
  'orange': [Color(0xFFF59E0B), Color(0xFFB45309)],
  'blue': [Color(0xFF3B82F6), Color(0xFF1E40AF)],
  'purple': [Color(0xFF8B5CF6), Color(0xFF5B21B6)],
  'dark': [Color(0xFF334155), Color(0xFF0F172A)],
};

String adCta(Map a) => (a['cta'] as String?)?.isNotEmpty == true
    ? a['cta'] as String
    : t(a['action'] == 'offer' ? 'Offer a ride' : a['action'] == 'link' ? 'Know more' : 'Find rides');

/// The Home-screen ad banner. Used by the app and by the Admin app preview,
/// so admins see exactly what passengers see.
class AdBanner extends StatelessWidget {
  final Map a;
  final Uint8List? localImage; // a freshly picked picture (Admin preview)
  final VoidCallback? onTap;
  const AdBanner(this.a, {super.key, this.localImage, this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = adColors[a['color']] ?? adColors['green']!;
    final url = a['image'] as String?;
    final hasImg = localImage != null || (url != null && url.isNotEmpty);
    final title = (a['title'] as String?)?.trim() ?? '';
    final sub = (a['subtitle'] as String?)?.trim() ?? '';
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: 136,
          child: Stack(fit: StackFit.expand, children: [
            DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: g, begin: Alignment.topLeft, end: Alignment.bottomRight))),
            if (hasImg)
              Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                width: 190,
                child: localImage != null
                    ? Image.memory(localImage!, fit: BoxFit.cover)
                    : Image.network(Api.fileUrl(url!), headers: Api.imageHeaders, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
            if (hasImg)
              Positioned(
                top: 0,
                bottom: 0,
                right: 120,
                width: 90,
                child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [g[1], g[1].withValues(alpha: 0)]))),
              ),
            if (hasImg) Positioned(top: 0, bottom: 0, left: 0, right: 190, child: ColoredBox(color: g[1].withValues(alpha: 0.0))),
            Positioned(
              top: 10,
              right: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(6)),
                child: const Text('Ad', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 14, hasImg ? 170 : 60, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title.isEmpty ? 'Your title' : title,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700, height: 1.2)),
                if (sub.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12)),
                  ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: C.yellow, borderRadius: BorderRadius.circular(10)),
                  child: Text('${adCta(a)} →', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.ink)),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
