import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../i18n.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'profile.dart';
import 'ride.dart';
import 'shell.dart';

typedef Place = Map<String, dynamic>;

class SearchTab extends StatefulWidget {
  const SearchTab({super.key});
  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  String kind = 'city';
  Place? from;
  Place? to;
  // Each mode keeps its own places, so Office commute starts empty.
  final Map<String, (Place?, Place?)> _saved = {};

  void _setKind(String v) {
    if (v == kind) return;
    setState(() {
      _saved[kind] = (from, to);
      kind = v;
      from = _saved[v]?.$1;
      to = _saved[v]?.$2;
    });
  }
  String date = todayYmd();
  String? ret;
  int seats = 1;
  List<Map<String, dynamic>> recent = [];

  @override
  void initState() {
    super.initState();
    final now = nowIndia();
    if (now.hour >= 21) date = ymd(now.add(const Duration(days: 1)));
    _loadRecent();
  }

  Future<void> _loadRecent() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('recent_searches');
    if (raw != null) {
      try {
        setState(() => recent = List<Map<String, dynamic>>.from(jsonDecode(raw)));
      } catch (_) {}
    }
  }

  Future<void> _saveRecent(Map<String, dynamic> s) async {
    recent.removeWhere((r) => r['from']['full'] == s['from']['full'] && r['to']['full'] == s['to']['full'] && r['kind'] == s['kind']);
    recent.insert(0, s);
    if (recent.length > 4) recent = recent.sublist(0, 4);
    final p = await SharedPreferences.getInstance();
    await p.setString('recent_searches', jsonEncode(recent));
    setState(() {});
  }

  Future<void> _pick(bool isFrom) async {
    final r = await Navigator.push<Place>(context, MaterialPageRoute(builder: (_) => PlacePicker(title: isFrom ? t('Leaving from') : t('Going to'))));
    if (r != null) setState(() => isFrom ? from = r : to = r);
  }

  Future<void> _pickDate() async {
    final today = parseYmd(todayYmd());
    final d = await showDatePicker(context: context, initialDate: parseYmd(date), firstDate: today, lastDate: today.add(const Duration(days: 90)));
    if (d != null) {
      setState(() {
        date = ymd(d);
        if (ret != null && ret!.compareTo(date) < 0) ret = null;
      });
    }
  }

  Future<void> _pickSeats() async {
    var n = seats;
    final r = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(3)))),
              const SizedBox(height: 14),
              Text(t('How many passengers?'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              Text(t('Up to 8 — for 7 and 8-seater cars too'), style: const TextStyle(fontSize: 13, color: C.muted)),
              const SizedBox(height: 18),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                IconButton.outlined(
                  iconSize: 28,
                  style: IconButton.styleFrom(side: const BorderSide(color: C.brand, width: 2), minimumSize: const Size(56, 56)),
                  onPressed: n > 1 ? () => set(() => n--) : null,
                  icon: const Icon(Icons.remove, color: C.green),
                ),
                Column(children: [
                  Text('$n', style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w700, height: 1.1)),
                  Text(t(n == 1 ? 'passenger' : 'passengers'), style: const TextStyle(color: C.muted)),
                ]),
                IconButton.outlined(
                  iconSize: 28,
                  style: IconButton.styleFrom(side: const BorderSide(color: C.brand, width: 2), minimumSize: const Size(56, 56)),
                  onPressed: n < 8 ? () => set(() => n++) : null,
                  icon: const Icon(Icons.add, color: C.green),
                ),
              ]),
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 1; i <= 8; i++)
                  GestureDetector(
                    onTap: () => set(() => n = i),
                    child: Container(
                      width: 26,
                      height: 26,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: i <= n ? C.brand : C.mint,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: i <= n ? C.brand : const Color(0xFFCDE5DA), width: 1.5),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 18),
              ElevatedButton(onPressed: () => Navigator.pop(c, n), child: Text(t('Done'))),
            ]),
          ),
        ),
      ),
    );
    if (r != null) setState(() => seats = r);
  }

  void _search({bool ladies = false}) {
    if (from == null || to == null) {
      toast(context, t('Choose where from and where to'), error: true);
      return;
    }
    final s = {'kind': kind, 'from': from, 'to': to, 'seats': seats};
    _saveRecent(Map<String, dynamic>.from(s));
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ResultsScreen(kind: kind, from: from!, to: to!, date: date, returnDate: ret, seats: seats, ladies: ladies)),
    );
  }

  Future<void> _pickReturn() async {
    final first = parseYmd(date);
    final d = await showDatePicker(
      context: context,
      initialDate: ret != null ? parseYmd(ret!) : first.add(const Duration(days: 1)),
      firstDate: first,
      lastDate: first.add(const Duration(days: 90)),
      helpText: t('Return date'),
      cancelText: ret != null ? t('No return') : t('Cancel'),
    );
    setState(() => ret = d == null ? null : ymd(d));
  }

  Widget _cell(String label, String? value, String hint, VoidCallback onTap, {EdgeInsets pad = const EdgeInsets.fromLTRB(20, 12, 20, 12)}) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: pad,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: C.muted)),
            const SizedBox(height: 2),
            Text(value ?? hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: value == null ? C.faint : C.ink)),
          ]),
        ),
      );

  String? _placeText(Place? p) {
    if (p == null) return null;
    final short = shortPlace(p['full'] as String);
    return short == p['city'] ? p['city'] as String : '$short, ${p['city']}';
  }

  @override
  Widget build(BuildContext context) {
    final s = Session.i;
    final female = s.me?['gender'] == 'female';
    final top = MediaQuery.of(context).padding.top;
    final name = ((s.me?['name'] ?? '') as String).trim();
    const line = Divider(height: 1, thickness: 1.5, color: Color(0xFFEEF1F0));
    return Container(
      color: C.bg,
      child: ListView(padding: EdgeInsets.zero, children: [
        // Header and search card share one Stack, so every part of the card can be tapped.
        Stack(children: [
          Positioned(left: 0, right: 0, top: 0, height: top + 250, child: Container(color: C.mint)),
          Padding(
            padding: EdgeInsets.fromLTRB(16, top + 14, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(children: [
                  const HopLogo(size: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('${t('Hello')}, ${name.isEmpty ? s.firstName : name}!',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                  ),
                  _Bell(count: s.unread),
                ]),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '${t('Share the ride.')}\n'),
                    TextSpan(text: t('Split the cost.'), style: const TextStyle(color: C.green)),
                  ]),
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, height: 1.15, letterSpacing: -0.5, color: C.ink),
                ),
              ),
              const SizedBox(height: 14),
              _Tabs(value: kind, onChanged: _setKind),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: C.brand, width: 2),
                  boxShadow: const [BoxShadow(color: Color(0x1A0F172A), blurRadius: 24, offset: Offset(0, 10))],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Stack(children: [
                    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      _cell(t('From'), _placeText(from), t(kind == 'commute' ? 'Area, landmark or office' : 'City or place'), () => _pick(true), pad: const EdgeInsets.fromLTRB(20, 12, 64, 12)),
                      line,
                      _cell(t('To'), _placeText(to), t(kind == 'commute' ? 'Area, landmark or office' : 'City or place'), () => _pick(false), pad: const EdgeInsets.fromLTRB(20, 12, 64, 12)),
                    ]),
                    Positioned(
                      right: 14,
                      top: 46,
                      child: Material(
                        color: Colors.white,
                        shape: const CircleBorder(side: BorderSide(color: C.field, width: 1.5)),
                        child: IconButton(
                          tooltip: t('Swap'),
                          icon: const Icon(Icons.swap_vert_rounded, color: C.green),
                          onPressed: () => setState(() {
                            final x = from;
                            from = to;
                            to = x;
                          }),
                        ),
                      ),
                    ),
                  ]),
                  line,
                  IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: _cell(t('Departure'), niceDate(date), '', _pickDate)),
                      const VerticalDivider(width: 1.5, thickness: 1.5, color: Color(0xFFEEF1F0)),
                      Expanded(
                        child: Stack(children: [
                          Positioned.fill(child: _cell(t('Return'), ret == null ? null : niceDate(ret), t('Date'), _pickReturn)),
                          if (ret != null)
                            Positioned(
                              right: 4,
                              top: 0,
                              bottom: 0,
                              child: IconButton(tooltip: t('No return'), icon: const Icon(Icons.close_rounded, size: 18, color: C.faint), onPressed: () => setState(() => ret = null)),
                            ),
                        ]),
                      ),
                    ]),
                  ),
                  line,
                  _cell(t('Passengers'), '$seats ${t(seats == 1 ? 'passenger' : 'passengers')}', '', _pickSeats),
                  Material(
                    color: C.green,
                    child: InkWell(
                      onTap: _search,
                      child: SizedBox(
                        height: 58,
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Icon(Icons.search_rounded, color: Colors.white),
                          const SizedBox(width: 8),
                          Text(t('Search'), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ]),
        const _AdsCarousel(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (recent.isNotEmpty) ...[
              const SizedBox(height: 18),
              SectionTitle(t('Recent searches')),
              CardBox(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Column(children: [
                  for (var i = 0; i < recent.length && i < 3; i++) ...[
                    if (i > 0) const Divider(),
                    _RecentRow(
                      r: recent[i],
                      onTap: () {
                        final r = recent[i];
                        setState(() {
                          if (kind != r['kind']) _saved[kind] = (from, to);
                          kind = r['kind'] as String;
                          from = Map<String, dynamic>.from(r['from']);
                          to = Map<String, dynamic>.from(r['to']);
                          seats = (r['seats'] ?? 1) as int;
                        });
                        _search();
                      },
                    ),
                  ],
                ]),
              ),
            ],
            if (female) ...[
              const SizedBox(height: 14),
              CardBox(
                color: C.amberBg,
                border: const Color(0xFFFDE68A),
                onTap: () => _search(ladies: true),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  const Icon(Icons.female_rounded, color: Color(0xFFB45309)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t('Ladies-only rides'), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(t('Women drivers & passengers only'), style: const TextStyle(fontSize: 12, color: C.muted)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right, color: C.muted),
                ]),
              ),
            ],
            const SizedBox(height: 14),
            InfoBox(t('HopHop is for sharing costs. Pay the driver directly in cash or UPI at pickup.'), icon: Icons.handshake_outlined, bg: C.mint, fg: C.green),
            const SizedBox(height: 130),
          ]),
        ),
      ]),
    );
  }
}

/// Promotions from the Admin app, shown under the search card. Hidden when there are none.
class _AdsCarousel extends StatefulWidget {
  const _AdsCarousel();
  @override
  State<_AdsCarousel> createState() => _AdsCarouselState();
}

class _AdsCarouselState extends State<_AdsCarousel> {
  List<Map<String, dynamic>> ads = [];
  final page = PageController();
  int at = 0;
  Timer? timer;

  static const _colors = {
    'green': [Color(0xFF0E9F6E), Color(0xFF065F46)],
    'orange': [Color(0xFFF59E0B), Color(0xFFB45309)],
    'blue': [Color(0xFF3B82F6), Color(0xFF1E40AF)],
    'purple': [Color(0xFF8B5CF6), Color(0xFF5B21B6)],
    'dark': [Color(0xFF334155), Color(0xFF0F172A)],
  };

  @override
  void initState() {
    super.initState();
    Api.get('/ads').then((r) {
      if (!mounted) return;
      setState(() => ads = List<Map<String, dynamic>>.from((r['ads'] as List).map((e) => Map<String, dynamic>.from(e))));
      if (ads.length > 1) {
        timer = Timer.periodic(const Duration(seconds: 5), (_) {
          if (!mounted || !page.hasClients) return;
          page.animateToPage((at + 1) % ads.length, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
        });
      }
    }).catchError((_) {});
  }

  @override
  void dispose() {
    timer?.cancel();
    page.dispose();
    super.dispose();
  }

  Future<void> _tap(Map<String, dynamic> a) async {
    Api.post('/ads/${a['id']}/tap', {}).catchError((_) => null);
    if (a['action'] == 'offer') HomeShell.go(2);
    if (a['action'] == 'link' && a['link'] != null) await launchUrl(Uri.parse(a['link'] as String), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    if (ads.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(children: [
        SizedBox(
          height: 136,
          child: PageView.builder(
            controller: page,
            itemCount: ads.length,
            onPageChanged: (i) => setState(() => at = i),
            itemBuilder: (c, i) {
              final a = ads[i];
              final g = _colors[a['color']] ?? _colors['green']!;
              final img = a['image'] as String?;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: GestureDetector(
                  onTap: () => _tap(a),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Stack(fit: StackFit.expand, children: [
                      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: g, begin: Alignment.topLeft, end: Alignment.bottomRight))),
                      if (img != null) Positioned.fill(left: 120, child: AuthImage(img)),
                      if (img != null)
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(gradient: LinearGradient(colors: [g[1], g[1].withValues(alpha: 0.85), g[1].withValues(alpha: 0)], stops: const [0, 0.45, 0.85])),
                          ),
                        ),
                      Positioned(
                        top: 10,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(6)),
                          child: const Text('Ad', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 110, 12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(a['title'] as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700, height: 1.2)),
                          if ((a['subtitle'] as String).isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(a['subtitle'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12)),
                            ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: C.yellow, borderRadius: BorderRadius.circular(10)),
                            child: Text('${a['cta'] ?? t(a['action'] == 'offer' ? 'Offer a ride' : a['action'] == 'link' ? 'Know more' : 'Find rides')} →',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.ink)),
                          ),
                        ]),
                      ),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
        if (ads.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < ads.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: i == at ? 16 : 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 2.5),
                  decoration: BoxDecoration(color: i == at ? C.brand : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(3)),
                ),
            ]),
          ),
      ]),
    );
  }
}

class _Bell extends StatelessWidget {
  final int count;
  const _Bell({required this.count});
  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: IconButton(
            tooltip: t('Notifications'),
            icon: const Icon(Icons.notifications_none_rounded, color: C.ink),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
          ),
        ),
        if (count > 0)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(color: C.red, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white, width: 2)),
              child: Text(count > 9 ? '9+' : '$count', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          ),
      ]);
}

class _Tabs extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const _Tabs({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final right = value == 'commute';
    Widget tab(String v, IconData icon, String label) {
      final on = value == v;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(v),
          child: SizedBox(
            height: 42,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 18, color: on ? Colors.white : C.muted),
              const SizedBox(width: 6),
              Flexible(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  style: TextStyle(fontFamily: 'Poppins', fontSize: 14, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? Colors.white : C.muted),
                  child: Text(label, overflow: TextOverflow.ellipsis),
                ),
              ),
            ]),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.field)),
      child: Stack(children: [
        // The green pill slides between the two options.
        Positioned.fill(
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: right ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              child: Container(decoration: BoxDecoration(color: C.green, borderRadius: BorderRadius.circular(11))),
            ),
          ),
        ),
        Row(children: [tab('city', Icons.directions_car_outlined, t('City to city')), tab('commute', Icons.repeat_rounded, t('Office commute'))]),
      ]),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  final String label;
  final Place? place;
  final bool filled;
  final VoidCallback onTap;
  const _PlaceRow({required this.label, required this.place, required this.filled, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 56, 10),
          child: Row(children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(shape: BoxShape.circle, color: filled ? C.brand : Colors.white, border: Border.all(color: C.brand, width: 2.5)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(fontSize: 12, color: C.muted)),
                Text(
                  place == null ? t('Choose place') : shortPlace(place!['full'] as String) == place!['city'] ? place!['city'] as String : '${shortPlace(place!['full'] as String)}, ${place!['city']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: place == null ? C.faint : C.ink),
                ),
              ]),
            ),
          ]),
        ),
      );
}

class _MiniField extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  const _MiniField({required this.icon, required this.label, required this.value, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Row(children: [
            Icon(icon, size: 20, color: C.green),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(fontSize: 12, color: C.muted)),
                Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
        ),
      );
}

class _RecentRow extends StatelessWidget {
  final Map<String, dynamic> r;
  final VoidCallback onTap;
  const _RecentRow({required this.r, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final commute = r['kind'] == 'commute';
    String name(Map p) => commute ? shortPlace(p['full'] as String) : p['city'] as String;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          const Icon(Icons.history_rounded, color: C.muted, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${name(r['from'])} → ${name(r['to'])}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(commute ? t('Office commute') : '${r['seats']} ${t(r['seats'] == 1 ? 'passenger' : 'passengers')}', style: const TextStyle(fontSize: 12, color: C.muted)),
            ]),
          ),
          const Icon(Icons.chevron_right, color: C.muted),
        ]),
      ),
    );
  }
}

/// Type a place, get suggestions (no map).
class PlacePicker extends StatefulWidget {
  final String title;
  const PlacePicker({super.key, required this.title});
  @override
  State<PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends State<PlacePicker> {
  final ctl = TextEditingController();
  Timer? debounce;
  List<Place> list = [];
  bool busy = false;
  String lastQ = '';

  void _changed(String q) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 300), () => _load(q.trim()));
  }

  Future<void> _load(String q) async {
    lastQ = q;
    if (q.length < 2) {
      setState(() => list = []);
      return;
    }
    setState(() => busy = true);
    try {
      final r = await Api.get('/places?q=${Uri.encodeQueryComponent(q)}');
      if (q == lastQ && mounted) setState(() => list = List<Place>.from((r['places'] as List).map((e) => Map<String, dynamic>.from(e))));
    } catch (e) {
      if (mounted) toast(context, e, error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  bool locating = false;
  Future<void> _here() async {
    setState(() => locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) throw ApiError(t('Please turn on Location (GPS) and try again'));
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) throw ApiError(t('Allow location permission to use your current location'));
      final pos = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)));
      final r = await Api.get('/places/reverse?lat=${pos.latitude}&lng=${pos.longitude}');
      if (mounted) Navigator.pop(context, Map<String, dynamic>.from(r['place']));
    } catch (e) {
      if (mounted) toast(context, e is ApiError ? e : t('Could not get your location. Please type it'), error: true);
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            controller: ctl,
            autofocus: true,
            onChanged: _changed,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: t('Type area, landmark or city'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: busy ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))) : null,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Material(
            color: C.mint,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: locating ? null : _here,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(color: C.brand, shape: BoxShape.circle),
                    child: locating
                        ? const Padding(padding: EdgeInsets.all(10), child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                        : const Icon(Icons.my_location_rounded, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t('Use my current location'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: C.green)),
                      Text(locating ? t('Finding you…') : t('Uses your phone GPS'), style: const TextStyle(fontSize: 12, color: C.muted)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(ctl.text.trim().length < 2 ? t('Start typing, for example "Hazratganj" or "Lucknow"') : busy ? '' : t('No places found. Try another spelling.'), textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
                )
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(indent: 56),
                  itemBuilder: (c, i) {
                    final p = list[i];
                    return ListTile(
                      leading: const Icon(Icons.place_outlined, color: C.green),
                      title: Text(p['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(p['full'] as String, maxLines: 2, overflow: TextOverflow.ellipsis),
                      onTap: () => Navigator.pop(context, p),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

class ResultsScreen extends StatefulWidget {
  final String kind;
  final Place from;
  final Place to;
  final String date;
  final String? returnDate;
  final int seats;
  final bool ladies;
  const ResultsScreen({super.key, required this.kind, required this.from, required this.to, required this.date, this.returnDate, required this.seats, this.ladies = false});
  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  late String date = widget.date;
  late String outDate = widget.date;
  late String? retDate = widget.returnDate;
  bool back = false; // showing the return trip
  Place get _from => back ? widget.to : widget.from;
  Place get _to => back ? widget.from : widget.to;
  String sort = 'time';
  bool instant = false;
  late bool ladies = widget.ladies;
  Key k = UniqueKey();

  Future<List> _load() async {
    final q = {
      'from': _from['city'],
      'to': _to['city'],
      'date': date,
      'seats': '${widget.seats}',
      'kind': widget.kind,
      'sort': sort,
      if (instant) 'instant': '1',
      if (ladies) 'ladies': '1',
    };
    final r = await Api.get('/rides/search?${Uri(queryParameters: q).query}');
    return r['rides'] as List;
  }

  void _re(VoidCallback f) => setState(() {
        f();
        k = UniqueKey();
      });

  @override
  Widget build(BuildContext context) {
    final commute = widget.kind == 'commute';
    final title = commute ? '${shortPlace(_from['full'])} → ${shortPlace(_to['full'])}' : '${_from['city']} → ${_to['city']}';
    void leg(bool b) {
      if (b == back) return;
      _re(() {
        if (back) {
          retDate = date;
        } else {
          outDate = date;
        }
        back = b;
        date = back ? retDate! : outDate;
      });
    }
    final female = Session.i.me?['gender'] == 'female';
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text('${niceDate(date)} · ${widget.seats} ${t(widget.seats == 1 ? 'passenger' : 'passengers')}', style: const TextStyle(fontSize: 12, color: C.muted, fontWeight: FontWeight.w400)),
        ]),
      ),
      body: Column(children: [
        if (retDate != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: const Color(0xFFEEF2F0), borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                for (final b in [false, true])
                  Expanded(
                    child: GestureDetector(
                      onTap: () => leg(b),
                      child: Container(
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: back == b ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(11)),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text(t(b ? 'Return' : 'Going'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: back == b ? C.green : C.muted)),
                          Text(niceDate(b ? (back ? date : retDate) : (back ? outDate : date)), style: const TextStyle(fontSize: 11, color: C.muted)),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        SizedBox(
          height: 56,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), children: [
            SelectChip(t('Earliest'), on: sort == 'time', onTap: () => _re(() => sort = 'time')),
            const SizedBox(width: 8),
            SelectChip(t('Lowest price'), on: sort == 'price', onTap: () => _re(() => sort = 'price')),
            const SizedBox(width: 8),
            SelectChip(t('Instant'), icon: Icons.bolt_rounded, on: instant, onTap: () => _re(() => instant = !instant)),
            if (female) ...[const SizedBox(width: 8), SelectChip(t('Ladies only'), icon: Icons.female_rounded, on: ladies, onTap: () => _re(() => ladies = !ladies))],
          ]),
        ),
        _DateStrip(date: date, onPick: (d) => _re(() => date = d)),
        Expanded(
          child: Loader<List>(
            key: k,
            load: _load,
            builder: (context, rides, reload) {
              if (rides.isEmpty) {
                return EmptyView(
                  icon: Icons.directions_car_outlined,
                  title: t('No rides yet for this day'),
                  body: commute
                      ? t('Office commute matches rides in the same city. Try another day, or offer your own ride.')
                      : t('Try another date, or check again later. New rides are added all the time.'),
                );
              }
              return RefreshIndicator(
                onRefresh: reload,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: rides.length + 1,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (c, i) {
                    if (i == 0) return Text('${rides.length} ${t(rides.length == 1 ? 'ride available' : 'rides available')}', style: const TextStyle(fontSize: 13, color: C.muted));
                    final r = Map<String, dynamic>.from(rides[i - 1]);
                    return RideCard(
                      ride: r,
                      commute: commute,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RideDetailScreen(rideId: r['id'] as String, date: date, seats: widget.seats))),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _DateStrip extends StatelessWidget {
  final String date;
  final ValueChanged<String> onPick;
  const _DateStrip({required this.date, required this.onPick});
  @override
  Widget build(BuildContext context) {
    final today = parseYmd(todayYmd());
    return SizedBox(
      height: 62,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: 21,
        itemBuilder: (c, i) {
          final d = today.add(Duration(days: i));
          final s = ymd(d);
          final on = s == date;
          return GestureDetector(
            onTap: () => onPick(s),
            child: Container(
              width: 50,
              margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              decoration: BoxDecoration(color: on ? C.green : Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? C.green : C.line)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(niceDate(s, relative: false).split(',').first, style: TextStyle(fontSize: 11, color: on ? Colors.white : C.muted)),
                Text('${d.day}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: on ? Colors.white : C.ink)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class RideCard extends StatelessWidget {
  final Map<String, dynamic> ride;
  final bool commute;
  final VoidCallback onTap;
  const RideCard({super.key, required this.ride, required this.onTap, this.commute = false});
  @override
  Widget build(BuildContext context) {
    final d = Map<String, dynamic>.from(ride['driver'] ?? {});
    final from = commute ? shortPlace(ride['fromName']) : shortPlace(ride['fromName']);
    final to = shortPlace(ride['toName']);
    return CardBox(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: RouteLine(fromTime: (ride['time'] ?? '') as String, from: from, to: to)),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(rupees(ride['price'] as num), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            Text(t('per seat'), style: const TextStyle(fontSize: 11, color: C.muted)),
          ]),
        ]),
        const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider()),
        Row(children: [
          Avatar(photo: d['photo'] as String?, name: (d['name'] ?? '') as String, size: 42, verified: d['verified'] == true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text((d['name'] ?? '') as String, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                if (d['verified'] == true) ...[const SizedBox(width: 4), const VerifiedBadge(size: 15)],
              ]),
              Row(children: [
                Stars(rating: d['rating'] as num?, count: (d['ratingCount'] ?? 0) as int, size: 13),
                if (ride['car'] != null) Flexible(child: Text(' · ${ride['car']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.muted))),
              ]),
              const SizedBox(height: 3),
              RelBadge(d['reliability'] as String?),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${ride['seatsLeft']} ${t('seats left')}', style: const TextStyle(fontSize: 12, color: C.muted)),
            const SizedBox(height: 4),
            Row(children: [
              if (ride['instant'] == true) Pill(t('Instant'), icon: Icons.bolt_rounded),
              if (ride['ladiesOnly'] == true) ...[const SizedBox(width: 4), Pill(t('Ladies only'), icon: Icons.female_rounded, bg: const Color(0xFFFEF3C7), fg: C.amber)],
            ]),
          ]),
        ]),
      ]),
    );
  }
}
