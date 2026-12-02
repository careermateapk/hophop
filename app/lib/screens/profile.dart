import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';

import '../api.dart';
import '../i18n.dart';
import '../legal_text.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'about_me.dart';
import 'auth.dart';
import 'offer.dart';
import 'ride.dart';
import 'shell.dart';
import 'verify_id.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: C.bg,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          toolbarHeight: 0,
          bottom: TabBar(
            labelColor: C.green,
            unselectedLabelColor: C.muted,
            indicatorColor: C.green,
            indicatorWeight: 3,
            labelStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 15, fontWeight: FontWeight.w700),
            unselectedLabelStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 15, fontWeight: FontWeight.w500),
            tabs: [Tab(text: t('About you')), Tab(text: t('Account'))],
          ),
        ),
        body: AnimatedBuilder(
          animation: Session.i,
          builder: (context, _) => TabBarView(children: [_aboutTab(context), _accountTab(context)]),
        ),
      ),
    );
  }

  static void _open(BuildContext context, Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  static Widget _section(String? title, List<Widget> rows) => Container(
        color: Colors.white,
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (title != null) Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 4), child: Text(t(title), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          ...rows,
        ]),
      );

  /// A row: leading widget, text, optional right text / badge.
  static Widget _line(Widget lead, String text, VoidCallback? onTap, {String? right, Widget? badge, bool link = false, Color? color, bool chevron = true}) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          child: Row(children: [
            lead,
            const SizedBox(width: 14),
            Expanded(
              child: Text(text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: color ?? (link ? C.green : C.ink), fontWeight: link || color != null ? FontWeight.w600 : FontWeight.w400)),
            ),
            if (badge != null) Padding(padding: const EdgeInsets.only(left: 6), child: badge),
            if (right != null) Padding(padding: const EdgeInsets.only(left: 8), child: Text(right, style: const TextStyle(fontSize: 12, color: C.faint))),
            if (onTap != null && chevron && !link && color == null) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.chevron_right, color: C.faint, size: 20)),
          ]),
        ),
      );

  static Widget _relRow(String role, Map? r, {required bool mine}) {
    final total = (r?['total'] ?? 0) as int, cancelled = (r?['cancelled'] ?? 0) as int;
    final lvl = (r?['level'] ?? 'new') as String;
    final bad = lvl == 'often';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
      child: Row(children: [
        Icon(Icons.event_busy_outlined, size: 22, color: bad ? const Color(0xFFB91C1C) : lvl == 'new' ? C.muted : C.green),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t(role == 'driver' ? 'As a driver' : 'As a passenger'), style: const TextStyle(fontSize: 14)),
            if (mine) Text('$total ${t(role == 'driver' ? 'bookings on your rides' : 'bookings')} · $cancelled ${t('cancelled by you')}', style: const TextStyle(fontSize: 12, color: C.muted)),
          ]),
        ),
        RelBadge(lvl, driver: role == 'driver'),
      ]),
    );
  }

  static Widget _reliability(Map? rel, {required bool mine, bool showDriver = true}) => _section(mine ? 'Your carpooling reliability' : 'Reliability', [
        _relRow('passenger', rel?['passenger'] as Map?, mine: mine),
        if (showDriver) _relRow('driver', rel?['driver'] as Map?, mine: mine),
        if (mine)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(t('Other members see this too. Cancel less and your badge improves.'), style: const TextStyle(fontSize: 12, color: C.muted)),
          ),
      ]);

  static Widget _ic(IconData i, {Color c = C.muted}) => Icon(i, size: 22, color: c);
  static Widget get _plus => Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.green, width: 2)),
        child: const Icon(Icons.add, size: 14, color: C.green),
      );
  static Widget get _tick => Container(
        width: 22,
        height: 22,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: C.green),
        child: const Icon(Icons.check, size: 14, color: Colors.white),
      );
  static Widget _badge(String s, {bool warn = true}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: warn ? C.amberBg : C.mint, borderRadius: BorderRadius.circular(8)),
        child: Text(t(s), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: warn ? C.amber : C.green)),
      );

  Future<void> _changePhoto(BuildContext context) async {
    final b64 = await pickPhotoBase64(context);
    if (b64 == null || !context.mounted) return;
    await act(context, () async {
      await Api.put('/me/photo', {'base64': b64});
      await Session.i.refresh();
    });
  }

  Widget _aboutTab(BuildContext context) {
    final me = Session.i.me ?? {};
    final idStatus = (me['idStatus'] ?? 'none') as String;
    final bio = (me['bio'] ?? '') as String;
    final prefs = (me['prefs'] as Map?) ?? {};
    final hasPrefs = prefs.values.any((v) => v != null);
    final driver = Session.i.driverStatus;
    final steps = <(bool, String, VoidCallback)>[
      (me['photo'] != null, 'Add a profile photo', () => _changePhoto(context)),
      (me['phone'] != null, 'Add your mobile number', () => _open(context, const ProfileSetupScreen(edit: true))),
      (true, 'Email', () {}),
      (bio.isNotEmpty, 'Write a mini bio', () => _open(context, const BioScreen())),
      (hasPrefs, 'Add travel preferences', () => _open(context, const TravelPrefsScreen())),
      (idStatus == 'approved' || idStatus == 'pending', 'Verify your ID', () => _open(context, const IdVerifyEntry())),
    ];
    final done = steps.where((s) => s.$1).length;
    final next = steps.where((s) => !s.$1).firstOrNull;
    return RefreshIndicator(
      onRefresh: () => Session.i.refresh().catchError((_) {}),
      child: ListView(padding: const EdgeInsets.only(bottom: 130), children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
          child: InkWell(
            onTap: () => _open(context, UserProfileScreen(userId: me['id'] as String)),
            child: Row(children: [
              GestureDetector(
                onTap: () => _changePhoto(context),
                child: Stack(clipBehavior: Clip.none, children: [
                  Avatar(photo: me['photo'] as String?, name: (me['name'] ?? '') as String, size: 72, verified: driver == 'approved'),
                  Positioned(
                    left: driver == 'approved' ? -2 : null,
                    right: driver == 'approved' ? null : -2,
                    bottom: -2,
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(color: C.yellow, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                      child: const Icon(Icons.photo_camera_outlined, size: 14, color: C.ink),
                    ),
                  ),
                ]),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text((me['name'] ?? '') as String, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
                  Row(children: [
                    const Icon(Icons.star_rounded, size: 16, color: Color(0xFFF59E0B)),
                    const SizedBox(width: 3),
                    Text(me['rating'] != null ? '${me['rating']} · ${me['ratingCount']} ${t('ratings')}' : t('New member'), style: const TextStyle(fontSize: 13, color: C.muted)),
                  ]),
                  const SizedBox(height: 2),
                  Text('${t('See your public profile')} ›', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: C.green)),
                ]),
              ),
              const Icon(Icons.chevron_right, color: C.faint),
            ]),
          ),
        ),
        if (next != null)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 2),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: C.mint, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('Complete your profile'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(t('A complete profile helps members trust you and travel with you.'), style: const TextStyle(fontSize: 12, color: C.muted)),
              const SizedBox(height: 10),
              Text('$done / ${steps.length} ${t('complete')}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(children: [
                for (var i = 0; i < steps.length; i++)
                  Expanded(
                    child: Container(
                      height: 6,
                      margin: EdgeInsets.only(right: i < steps.length - 1 ? 4 : 0),
                      decoration: BoxDecoration(color: i < done ? C.green : const Color(0xFFCDE5DA), borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
              ]),
              const SizedBox(height: 10),
              InkWell(onTap: next.$3, child: Text('${t(next.$2)} →', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: C.green))),
            ]),
          ),
        _section(null, [
          _line(_ic(Icons.photo_camera_outlined, c: C.green), t('Edit profile picture'), () => _changePhoto(context), link: true),
          _line(_ic(Icons.edit_outlined, c: C.green), t('Edit personal details'), () => _open(context, const ProfileSetupScreen(edit: true)), link: true, right: t('Name, DOB, gender')),
        ]),
        _section('Verify your profile', [
          _line(
            idStatus == 'approved' ? _tick : _plus,
            idStatus == 'approved' ? t('ID verified') : t('Verify your Govt. ID'),
            () => _open(context, const IdVerifyEntry()),
            link: idStatus != 'approved',
            badge: idStatus == 'pending' ? _badge('In review') : idStatus == 'rejected' ? _badge('Try again') : null,
          ),
          _line(_tick, (me['email'] ?? '') as String, null, right: 'Google ✓'),
          if (me['phone'] != null) _line(_tick, '+91 ${me['phone']}', null),
        ]),
        _reliability(me['reliability'] as Map?, mine: true),
        _section('About you', [
          _line(bio.isEmpty ? _plus : _ic(Icons.format_quote_rounded), bio.isEmpty ? t('Add a mini bio') : bio, () => _open(context, const BioScreen()), link: bio.isEmpty),
          _line(hasPrefs ? _ic(Icons.tune_rounded) : _plus, t('Edit travel preferences'), () => _open(context, const TravelPrefsScreen()), link: true),
          if (hasPrefs) Padding(padding: const EdgeInsets.fromLTRB(56, 0, 20, 14), child: PrefsChips(prefs)),
        ]),
        _section('Vehicles', [
          _line(
            driver == 'approved' ? _ic(Icons.directions_car_outlined) : _plus,
            driver == 'approved' ? t('My driver details') : t('Add vehicle'),
            () => _open(context, const OfferEntry()),
            link: driver != 'approved',
            badge: driver == 'pending' ? _badge('In review') : null,
          ),
        ]),
      ]),
    );
  }

  Widget _accountTab(BuildContext context) {
    final me = Session.i.me ?? {};
    final status = Session.i.driverStatus;
    return ListView(padding: const EdgeInsets.only(bottom: 130), children: [
      _section(null, [
        _line(_ic(Icons.star_outline_rounded), t('Ratings & reviews'),
            () => _open(context, status == 'approved' ? UserProfileScreen(userId: me['id'] as String, reviewsOnly: true) : const OfferEntry())),
        _line(_ic(Icons.contact_phone_outlined), t('Emergency contacts'), () => _open(context, const EmergencyContactsScreen()), right: '${(me['emergency'] as List? ?? []).length}'),
        _line(_ic(Icons.directions_car_outlined), status == 'approved' ? t('My driver details') : t('Become a driver'), () => _open(context, const OfferEntry()),
            badge: status == 'pending' ? _badge('In review') : status == 'approved' ? _badge('Verified', warn: false) : null),
        _line(_ic(Icons.account_balance_wallet_outlined), t('Earnings'), () => _open(context, const EarningsScreen())),
      ]),
      _section(null, [
        _line(_ic(Icons.notifications_none_rounded), t('Notifications'), () => _open(context, const NotificationsScreen())),
        _line(_ic(Icons.language), t('Language'), () => _language(context), right: I18n.lang == 'hi' ? 'हिन्दी' : 'English'),
      ]),
      _section(null, [
        _line(_ic(Icons.help_outline), t('Help & support'), () => _open(context, const SupportScreen())),
        _line(_ic(Icons.description_outlined), t('Terms & Conditions'), () => _open(context, const LegalScreen(title: 'Terms & Conditions', text: termsText))),
        _line(_ic(Icons.privacy_tip_outlined), t('Privacy Policy'), () => _open(context, const LegalScreen(title: 'Privacy Policy', text: privacyText))),
      ]),
      _section(null, [
        _line(_ic(Icons.logout, c: C.red), t('Log out'), () async {
          if (await confirm(context, 'Log out?', 'You can log in again with Google anytime.', ok: 'Log out')) Session.i.logout();
        }, color: C.red),
        _line(_ic(Icons.delete_outline), t('Delete account'), () => _delete(context), color: C.muted),
      ]),
      const SizedBox(height: 16),
      const Center(child: Text('HopHop v1.1', style: TextStyle(fontSize: 12, color: C.faint))),
    ]);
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
    final c = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const _ContactSheet(),
    );
    if (c == null) return;
    setState(() => list.add(c));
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
                title: Row(children: [
                  Flexible(child: Text(list[i]['name'] as String, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                  if ((list[i]['relation'] ?? '').toString().isNotEmpty) ...[const SizedBox(width: 6), Pill(t(list[i]['relation'] as String))],
                ]),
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
        if (list.length < 3)
          OutlinedButton.icon(
            onPressed: busy ? null : _add,
            icon: const Icon(Icons.add),
            label: Text(list.isEmpty ? t('Add contact') : '${t('Add contact')} (${3 - list.length} ${t('more')})'),
          ),
      ]),
    );
  }
}

/// Bottom sheet to add one emergency contact: pick from phone contacts or type, plus relation.
class _ContactSheet extends StatefulWidget {
  const _ContactSheet();
  @override
  State<_ContactSheet> createState() => _ContactSheetState();
}

class _ContactSheetState extends State<_ContactSheet> {
  final name = TextEditingController();
  final phone = TextEditingController();
  String? relation;
  static const relations = ['Mother', 'Father', 'Brother', 'Sister', 'Spouse', 'Friend', 'Other'];

  Future<void> _pick() async {
    try {
      // dynamic: works across plugin versions (fullName, selectedPhoneNumber, phoneNumbers)
      final dynamic c = await FlutterNativeContactPicker().selectPhoneNumber();
      if (c == null) return;
      final List nums = (c.phoneNumbers as List?) ?? const [];
      final String raw = (c.selectedPhoneNumber as String?) ?? (nums.isNotEmpty ? '${nums.first}' : '');
      var digits = raw.replaceAll(RegExp(r'\D'), '');
      if (digits.length > 10) digits = digits.substring(digits.length - 10);
      setState(() {
        final String? full = c.fullName as String?;
        if (full != null && full.isNotEmpty) name.text = full;
        phone.text = digits;
      });
    } catch (_) {
      if (mounted) toast(context, t('Could not open contacts. Please type the number'), error: true);
    }
  }

  void _done() {
    final p = phone.text.replaceAll(RegExp(r'\D'), '');
    if (name.text.trim().isEmpty || !RegExp(r'^[6-9]\d{9}$').hasMatch(p)) {
      toast(context, t('Enter a name and a valid 10-digit mobile number'), error: true);
      return;
    }
    Navigator.pop(context, {'name': name.text.trim(), 'phone': p, if (relation != null) 'relation': relation});
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(3)))),
            const SizedBox(height: 16),
            Text(t('Add an emergency contact'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(t('In trouble, they get your live location.'), style: const TextStyle(fontSize: 13, color: C.muted)),
            const SizedBox(height: 16),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _pick,
              child: Container(
                height: 50,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: C.brand, width: 1.5)),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.contacts_outlined, color: C.green, size: 20),
                  const SizedBox(width: 8),
                  Text(t('Choose from phone contacts'), style: const TextStyle(color: C.green, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            Center(child: Text('— ${t('or type it')} —', style: const TextStyle(fontSize: 12, color: C.faint))),
            const SizedBox(height: 8),
            FieldLabel(t('Name')),
            TextField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(hintText: t('Name, e.g. Mummy'), prefixIcon: const Icon(Icons.person_outline)),
            ),
            const SizedBox(height: 12),
            FieldLabel(t('Mobile number')),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              decoration: const InputDecoration(
                counterText: '',
                hintText: '98765 43210',
                prefixIcon: Padding(padding: EdgeInsets.fromLTRB(14, 14, 8, 14), child: Text('🇮🇳 +91', style: TextStyle(fontWeight: FontWeight.w600))),
              ),
            ),
            const SizedBox(height: 12),
            FieldLabel(t('Relation')),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final r in relations) SelectChip(t(r), on: relation == r, onTap: () => setState(() => relation = relation == r ? null : r)),
            ]),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: _done, child: Text(t('Save contact'))),
          ]),
        ),
      ),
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
    if (p[0] == 'id') w = const IdVerifyEntry();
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
    if (go.startsWith('offer') || go.startsWith('driver') || go.startsWith('id')) return Icons.verified_user_outlined;
    if (go.startsWith('profile')) return Icons.star_outline_rounded;
    return Icons.directions_car_outlined;
  }
}

/// Another person's public profile with reviews.
class UserProfileScreen extends StatelessWidget {
  final String userId;
  /// Open straight at the reviews (Account → Ratings & reviews).
  final bool reviewsOnly;
  const UserProfileScreen({super.key, required this.userId, this.reviewsOnly = false});
  @override
  Widget build(BuildContext context) {
    final mine = userId == Session.i.me?['id'];
    return Scaffold(
      appBar: AppBar(
        title: Text(t(reviewsOnly ? 'Ratings & reviews' : mine ? 'Your public profile' : 'Profile')),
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
          final isDriver = u['verified']?['driver'] == true;
          final rel = d['reliability'] as Map?;
          final reviewList = [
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
          ];
          if (reviewsOnly) {
            return ListView(padding: const EdgeInsets.all(16), children: [
              CardBox(
                child: Row(children: [
                  const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 36),
                  const SizedBox(width: 10),
                  Text(u['rating'] != null ? '${u['rating']}' : '–', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 8),
                  Text('${u['ratingCount'] ?? 0} ${t('ratings')}', style: const TextStyle(color: C.muted)),
                ]),
              ),
              const SizedBox(height: 12),
              ...reviewList,
            ]);
          }
          return ListView(padding: EdgeInsets.zero, children: [
            if (mine)
              Container(
                color: C.amberBg,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Text(t('This is how other members see you'), style: const TextStyle(color: C.amber, fontSize: 13)),
              ),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              child: Column(children: [
                Avatar(photo: u['photo'] as String?, name: u['name'] as String, size: 88, verified: isDriver),
                const SizedBox(height: 10),
                Text(u['name'] as String, textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
                Stars(rating: u['rating'] as num?, count: (u['ratingCount'] ?? 0) as int),
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
                  if (isDriver)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: C.mint, borderRadius: BorderRadius.circular(20)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const VerifiedBadge(size: 15),
                        const SizedBox(width: 4),
                        Text(t('Verified driver'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.green)),
                      ]),
                    ),
                  if (u['verified']?['id'] == true && !isDriver) Pill(t('Verified ID'), icon: Icons.verified_rounded),
                  if (u['verified']?['phone'] == true) Pill(t('Mobile added'), icon: Icons.phone_outlined, bg: const Color(0xFFF1F5F4), fg: C.muted),
                ]),
                if ((u['bio'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('“${u['bio']}”', textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontStyle: FontStyle.italic)),
                ],
                if (u['prefs'] is Map && (u['prefs'] as Map).isNotEmpty) ...[const SizedBox(height: 10), PrefsChips(u['prefs'] as Map)],
                const SizedBox(height: 14),
                Row(children: [
                  _stat('${d['ridesGiven']}', t('Rides given')),
                  _stat('${d['ridesTaken']}', t('Rides taken')),
                  _stat('${u['memberSince']}', t('Member since')),
                ]),
              ]),
            ),
            ProfileTab._reliability(rel, mine: false, showDriver: isDriver || ((rel?['driver']?['total'] ?? 0) as int) > 0),
            if (d['car'] != null)
              ProfileTab._section('Vehicle', [
                ProfileTab._line(const Icon(Icons.directions_car_outlined, color: C.muted, size: 22), '${d['car']['model']} · ${d['car']['color']}', null),
              ]),
            if (isDriver) Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: reviewList)),
            const SizedBox(height: 24),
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
