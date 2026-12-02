import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../legal_text.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'auth.dart';
import 'offer.dart';
import 'ride.dart';
import 'shell.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Session.i,
      builder: (context, _) {
        final me = Session.i.me ?? {};
        final status = Session.i.driverStatus;
        Widget row(IconData i, String label, VoidCallback onTap, {String? right, Color? color}) => InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(children: [
                  Icon(i, color: color ?? C.muted, size: 22),
                  const SizedBox(width: 14),
                  Expanded(child: Text(t(label), style: TextStyle(fontSize: 14, color: color ?? C.ink, fontWeight: color != null ? FontWeight.w700 : FontWeight.w400))),
                  if (right != null) Text(right, style: const TextStyle(fontSize: 13, color: C.muted)),
                  if (color == null) const Icon(Icons.chevron_right, color: C.faint, size: 20),
                ]),
              ),
            );
        void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
        return Scaffold(
          appBar: AppBar(title: Text(t('Profile')), automaticallyImplyLeading: false),
          body: RefreshIndicator(
            onRefresh: () => Session.i.refresh().catchError((_) {}),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 130), children: [
              CardBox(
                child: Column(children: [
                  Avatar(photo: me['photo'] as String?, name: (me['name'] ?? '') as String, size: 84),
                  const SizedBox(height: 8),
                  Text((me['name'] ?? '') as String, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Stars(rating: me['rating'] as num?, count: (me['ratingCount'] ?? 0) as int),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
                    if (me['phone'] != null) Pill(t('Mobile added'), icon: Icons.phone_outlined),
                    if (status == 'approved') Pill(t('ID & DL verified'), icon: Icons.verified_user_outlined),
                    if (status == 'pending') Pill(t('Driver check pending'), icon: Icons.hourglass_top_rounded, bg: C.amberBg, fg: C.amber),
                  ]),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(160, 40)),
                    onPressed: () => open(const ProfileSetupScreen(edit: true)),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: Text(t('Edit profile')),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              CardBox(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                child: Column(children: [
                  row(Icons.directions_car_outlined, status == 'approved' ? 'My driver details' : 'Become a driver', () => open(const OfferEntry()),
                      right: status == 'approved' ? t('Verified') : status == 'pending' ? t('In review') : null),
                  const Divider(),
                  row(Icons.account_balance_wallet_outlined, 'Earnings', () => open(const EarningsScreen())),
                  const Divider(),
                  row(Icons.contact_phone_outlined, 'Emergency contacts', () => open(const EmergencyContactsScreen()), right: '${(me['emergency'] as List? ?? []).length}'),
                  const Divider(),
                  row(Icons.star_outline_rounded, 'My reviews', () => open(UserProfileScreen(userId: me['id'] as String))),
                  const Divider(),
                  row(Icons.language, 'Language', () => _language(context), right: I18n.lang == 'hi' ? 'हिन्दी' : 'English'),
                  const Divider(),
                  row(Icons.help_outline, 'Help & support', () => open(const SupportScreen())),
                  const Divider(),
                  row(Icons.description_outlined, 'Terms & Conditions', () => open(const LegalScreen(title: 'Terms & Conditions', text: termsText))),
                  const Divider(),
                  row(Icons.privacy_tip_outlined, 'Privacy Policy', () => open(const LegalScreen(title: 'Privacy Policy', text: privacyText))),
                ]),
              ),
              const SizedBox(height: 12),
              CardBox(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                child: Column(children: [
                  row(Icons.logout, 'Log out', () async {
                    if (await confirm(context, 'Log out?', 'You can log in again with Google anytime.', ok: 'Log out')) Session.i.logout();
                  }, color: C.red),
                  const Divider(),
                  row(Icons.delete_outline, 'Delete account', () => _delete(context), color: C.red),
                ]),
              ),
              const SizedBox(height: 16),
              const Center(child: Text('HopHop v1.0', style: TextStyle(fontSize: 12, color: C.faint))),
            ]),
          ),
        );
      },
    );
  }

  Future<void> _language(BuildContext context) async {
    final r = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: const Text('English'), trailing: I18n.lang == 'en' ? const Icon(Icons.check, color: C.green) : null, onTap: () => Navigator.pop(c, 'en')),
          ListTile(title: const Text('हिन्दी'), trailing: I18n.lang == 'hi' ? const Icon(Icons.check, color: C.green) : null, onTap: () => Navigator.pop(c, 'hi')),
        ]),
      ),
    );
    if (r == null || !context.mounted) return;
    await act(context, () async {
      final res = await Api.put('/me', {'lang': r});
      Session.i.setMe(Map<String, dynamic>.from(res['user']));
    });
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await confirm(
      context,
      'Delete your account?',
      'Your profile, mobile number, photo and driver documents will be deleted. Upcoming bookings will be cancelled. This cannot be undone.',
      ok: 'Delete',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    if (await act(context, () => Api.delete('/me'))) {
      await Session.i.logout();
    }
  }
}

class EarningsScreen extends StatefulWidget {
  const EarningsScreen({super.key});
  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  late DateTime month = DateTime(nowIndia().year, nowIndia().month);
  Key k = UniqueKey();
  String get m => '${month.year}-${month.month.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    const names = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    final isNow = month.year == nowIndia().year && month.month == nowIndia().month;
    return Scaffold(
      appBar: AppBar(title: Text(t('Earnings'))),
      body: Loader<Map<String, dynamic>>(
        key: k,
        load: () async => Map<String, dynamic>.from(await Api.get('/earnings?month=$m')),
        builder: (context, d, reload) {
          final items = List<Map>.from(d['items'] ?? []);
          return ListView(padding: const EdgeInsets.all(16), children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: C.green, borderRadius: BorderRadius.circular(18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  IconButton(
                    onPressed: () => setState(() {
                      month = DateTime(month.year, month.month - 1);
                      k = UniqueKey();
                    }),
                    icon: const Icon(Icons.chevron_left, color: Colors.white),
                  ),
                  Expanded(child: Text('${t(names[month.month - 1])} ${month.year}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
                  IconButton(
                    onPressed: isNow
                        ? null
                        : () => setState(() {
                              month = DateTime(month.year, month.month + 1);
                              k = UniqueKey();
                            }),
                    icon: Icon(Icons.chevron_right, color: isNow ? Colors.white38 : Colors.white),
                  ),
                ]),
                Text(rupees(d['total'] as num), style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w700)),
                Text('${d['rides']} ${t('rides')} · ${d['passengers']} ${t('passengers')}', style: const TextStyle(color: Colors.white)),
              ]),
            ),
            const SizedBox(height: 12),
            InfoBox(t('Passengers pay you directly in cash or UPI. This is your record of confirmed rides.'), icon: Icons.account_balance_wallet_outlined, bg: Colors.white, fg: C.muted),
            const SizedBox(height: 12),
            if (items.isEmpty) EmptyView(icon: Icons.receipt_long_outlined, title: t('No rides this month'))
            else
              CardBox(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                child: Column(children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const Divider(),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${items[i]['from']} → ${items[i]['to']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text('${niceDate(items[i]['date'] as String, relative: false)} · ${items[i]['passengers']} ${t('passengers')}', style: const TextStyle(fontSize: 12, color: C.muted)),
                          ]),
                        ),
                        Text('+${rupees(items[i]['amount'] as num)}', style: const TextStyle(fontWeight: FontWeight.w700, color: C.green, fontSize: 16)),
                      ]),
                    ),
                  ],
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

class EmergencyContactsScreen extends StatefulWidget {
  const EmergencyContactsScreen({super.key});
  @override
  State<EmergencyContactsScreen> createState() => _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState extends State<EmergencyContactsScreen> {
  late List<Map<String, dynamic>> list = List<Map<String, dynamic>>.from((Session.i.me?['emergency'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)));
  bool busy = false;

  Future<void> _save() async {
    setState(() => busy = true);
    await act(context, () async {
      final r = await Api.put('/me', {'emergency': list});
      Session.i.setMe(Map<String, dynamic>.from(r['user']));
    });
    if (mounted) setState(() => busy = false);
  }

  Future<void> _add() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('Add emergency contact')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: InputDecoration(hintText: t('Name, e.g. Mummy'))),
          const SizedBox(height: 10),
          TextField(controller: phone, keyboardType: TextInputType.phone, maxLength: 10, decoration: const InputDecoration(prefixText: '+91 ', counterText: '')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t('Add'))),
        ],
      ),
    );
    if (ok != true) return;
    final p = phone.text.replaceAll(RegExp(r'\D'), '');
    if (name.text.trim().isEmpty || !RegExp(r'^[6-9]\d{9}$').hasMatch(p)) {
      if (mounted) toast(context, t('Enter a name and a valid 10-digit mobile number'), error: true);
      return;
    }
    setState(() => list.add({'name': name.text.trim(), 'phone': p}));
    await _save();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Emergency contacts'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        InfoBox(t('These people get your location when you press SOS or share your trip. Up to 3 contacts.'), icon: Icons.shield_outlined),
        const SizedBox(height: 12),
        for (var i = 0; i < list.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardBox(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Avatar(name: list[i]['name'] as String, size: 40),
                title: Text(list[i]['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('+91 ${list[i]['phone']}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: C.red),
                  onPressed: busy
                      ? null
                      : () async {
                          setState(() => list.removeAt(i));
                          await _save();
                        },
                ),
              ),
            ),
          ),
        if (list.length < 3) OutlinedButton.icon(onPressed: busy ? null : _add, icon: const Icon(Icons.add), label: Text(t('Add contact'))),
      ]),
    );
  }
}

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});
  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  List<Map<String, dynamic>> msgs = [];
  final ctl = TextEditingController();
  bool loading = true;
  bool sending = false;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 15), (_) => _load());
    Api.post('/notifications/read', {'go': 'support'}).catchError((_) => null);
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/support');
      if (mounted) setState(() => msgs = List<Map<String, dynamic>>.from((r['messages'] as List).map((e) => Map<String, dynamic>.from(e))));
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  Future<void> _send() async {
    final text = ctl.text.trim();
    if (text.isEmpty) return;
    setState(() => sending = true);
    if (await act(context, () => Api.post('/support', {'text': text}))) {
      ctl.clear();
      await _load();
    }
    if (mounted) setState(() => sending = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Help & support'))),
      body: Column(children: [
        Expanded(
          child: loading
              ? const LoadingView()
              : ListView(padding: const EdgeInsets.all(16), children: [
                  InfoBox(t('Write to the HopHop team here. We usually reply within a day. In an emergency, call 112.'), icon: Icons.support_agent),
                  const SizedBox(height: 12),
                  for (final m in msgs)
                    Align(
                      alignment: m['fromSupport'] == true ? Alignment.centerLeft : Alignment.centerRight,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: m['fromSupport'] == true ? Colors.white : C.mint,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFEAEFEC)),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          if (m['fromSupport'] == true) Text(t('HopHop support'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: C.green)),
                          Text(m['text'] as String),
                          Text(timeAgo(m['at'] as String), style: const TextStyle(fontSize: 11, color: C.muted)),
                        ]),
                      ),
                    ),
                ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(children: [
              Expanded(child: TextField(controller: ctl, minLines: 1, maxLines: 4, decoration: InputDecoration(hintText: t('Type your question…')))),
              const SizedBox(width: 8),
              IconButton.filled(style: IconButton.styleFrom(backgroundColor: C.green), onPressed: sending ? null : _send, icon: const Icon(Icons.send_rounded, color: Colors.white)),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Shows Terms / Privacy (simple markdown: headings, lists, bold).
class LegalScreen extends StatelessWidget {
  final String title;
  final String text;
  const LegalScreen({super.key, required this.title, required this.text});

  List<InlineSpan> _inline(String s, TextStyle base) {
    final out = <InlineSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*|\[(.+?)\]\((.+?)\)');
    var i = 0;
    for (final m in re.allMatches(s)) {
      if (m.start > i) out.add(TextSpan(text: s.substring(i, m.start)));
      out.add(TextSpan(text: m.group(1) ?? m.group(2), style: const TextStyle(fontWeight: FontWeight.w700)));
      i = m.end;
    }
    if (i < s.length) out.add(TextSpan(text: s.substring(i)));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (final raw in text.split('\n')) {
      final line = raw.trimRight();
      if (line.isEmpty) continue;
      if (line.startsWith('# ')) continue; // title is in the app bar
      if (line.startsWith('## ')) {
        children.add(Padding(padding: const EdgeInsets.only(top: 18, bottom: 6), child: Text(line.substring(3), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))));
        continue;
      }
      final bullet = RegExp(r'^(- |\d+\. )').firstMatch(line);
      const base = TextStyle(fontSize: 14, height: 1.5, color: C.ink, fontFamily: 'Poppins');
      if (bullet != null) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 4, left: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(bullet.group(1)!.startsWith('-') ? '•  ' : bullet.group(1)!, style: base),
            Expanded(child: Text.rich(TextSpan(children: _inline(line.substring(bullet.end), base)), style: base)),
          ]),
        ));
      } else {
        children.add(Padding(padding: const EdgeInsets.only(bottom: 8), child: Text.rich(TextSpan(children: _inline(line, base)), style: base)));
      }
    }
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(t(title))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 32), children: children),
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void dispose() {
    Api.post('/notifications/read').then((_) => Session.i.refresh()).catchError((_) {});
    super.dispose();
  }

  void _open(String go) {
    final p = go.split(':');
    Widget? w;
    if (p[0] == 'booking' && p.length > 1) w = BookingScreen(bookingId: p[1]);
    if (p[0] == 'ride' && p.length > 2) w = RideDetailScreen(rideId: p[1], date: p[2]);
    if (p[0] == 'chat' && p.length > 1) w = BookingScreen(bookingId: p[1]);
    if (p[0] == 'support') w = const SupportScreen();
    if (p[0] == 'offer' || p[0] == 'driver') w = const OfferEntry();
    if (p[0] == 'trips') {
      Navigator.pop(context);
      HomeShell.go(1);
      return;
    }
    if (p[0] == 'profile') {
      Navigator.pop(context);
      HomeShell.go(4);
      return;
    }
    if (w != null) Navigator.push(context, MaterialPageRoute(builder: (_) => w!));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Notifications'))),
      body: Loader<List>(
        load: () async => (await Api.get('/notifications'))['notifications'] as List,
        builder: (context, list, reload) {
          if (list.isEmpty) return EmptyView(icon: Icons.notifications_none_rounded, title: t('No notifications yet'));
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (c, i) {
                final n = list[i];
                return ListTile(
                  tileColor: n['read'] == true ? null : const Color(0xFFF3FBF7),
                  leading: CircleAvatar(backgroundColor: C.mint, child: Icon(_icon(n['go'] as String? ?? ''), color: C.green, size: 20)),
                  title: Text(t(n['title'] as String), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  subtitle: Text('${n['body']}\n${timeAgo(n['at'] as String)}', style: const TextStyle(fontSize: 13)),
                  isThreeLine: true,
                  onTap: () => _open(n['go'] as String? ?? ''),
                );
              },
            ),
          );
        },
      ),
    );
  }

  IconData _icon(String go) {
    if (go.startsWith('chat')) return Icons.chat_bubble_outline;
    if (go.startsWith('support')) return Icons.support_agent;
    if (go.startsWith('offer') || go.startsWith('driver')) return Icons.verified_user_outlined;
    if (go.startsWith('profile')) return Icons.star_outline_rounded;
    return Icons.directions_car_outlined;
  }
}

/// Another person's public profile with reviews.
class UserProfileScreen extends StatelessWidget {
  final String userId;
  const UserProfileScreen({super.key, required this.userId});
  @override
  Widget build(BuildContext context) {
    final mine = userId == Session.i.me?['id'];
    return Scaffold(
      appBar: AppBar(
        title: Text(t(mine ? 'My reviews' : 'Profile')),
        actions: [
          if (!mine)
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'report') reportUser(context, userId);
                if (v == 'block' && await confirm(context, 'Block this person?', 'You will not see each other\'s rides.', ok: 'Block', danger: true)) {
                  if (context.mounted && await act(context, () => Api.post('/users/$userId/block')) && context.mounted) toast(context, t('Blocked'));
                }
              },
              itemBuilder: (_) => [PopupMenuItem(value: 'report', child: Text(t('Report'))), PopupMenuItem(value: 'block', child: Text(t('Block')))],
            ),
        ],
      ),
      body: Loader<Map<String, dynamic>>(
        load: () async => Map<String, dynamic>.from(await Api.get('/users/$userId')),
        builder: (context, d, reload) {
          final u = Map<String, dynamic>.from(d['user']);
          final reviews = List<Map>.from(d['reviews'] ?? []);
          return ListView(padding: const EdgeInsets.all(16), children: [
            CardBox(
              child: Column(children: [
                Avatar(photo: u['photo'] as String?, name: u['name'] as String, size: 84),
                const SizedBox(height: 8),
                Text(u['name'] as String, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                Stars(rating: u['rating'] as num?, count: (u['ratingCount'] ?? 0) as int),
                const SizedBox(height: 8),
                Wrap(spacing: 6, children: [
                  if (u['verified']?['driver'] == true) Pill(t('ID & DL verified'), icon: Icons.verified_user_outlined),
                  if (u['verified']?['phone'] == true) Pill(t('Mobile added'), icon: Icons.phone_outlined),
                ]),
                if (d['car'] != null) ...[const SizedBox(height: 8), Text('${d['car']['model']} · ${d['car']['color']}', style: const TextStyle(color: C.muted))],
                const SizedBox(height: 12),
                Row(children: [
                  _stat('${d['ridesGiven']}', t('Rides given')),
                  _stat('${d['ridesTaken']}', t('Rides taken')),
                  _stat('${u['memberSince']}', t('Member since')),
                ]),
              ]),
            ),
            const SizedBox(height: 12),
            SectionTitle('${t('Reviews')} (${reviews.length})'),
            if (reviews.isEmpty) CardBox(child: Text(t('No reviews yet'), style: const TextStyle(color: C.muted))),
            for (final r in reviews)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CardBox(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Avatar(photo: r['photo'] as String?, name: r['by'] as String, size: 32),
                      const SizedBox(width: 8),
                      Expanded(child: Text(r['by'] as String, style: const TextStyle(fontWeight: FontWeight.w700))),
                      for (var i = 0; i < (r['stars'] as int); i++) const Icon(Icons.star_rounded, size: 16, color: Color(0xFFF59E0B)),
                    ]),
                    if ((r['tags'] as List).isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, runSpacing: 6, children: [for (final tg in r['tags'] as List) Pill(t(tg as String))]),
                    ],
                    if ((r['comment'] as String? ?? '').isNotEmpty) ...[const SizedBox(height: 6), Text(r['comment'] as String)],
                    const SizedBox(height: 4),
                    Text(timeAgo(r['at'] as String), style: const TextStyle(fontSize: 11, color: C.muted)),
                  ]),
                ),
              ),
          ]);
        },
      ),
    );
  }

  Widget _stat(String v, String l) => Expanded(
        child: Column(children: [
          Text(v, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          Text(l, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: C.muted)),
        ]),
      );
}
