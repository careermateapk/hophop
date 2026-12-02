import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../api.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'ad_banner.dart';
import 'festive.dart';

/// HopHop Admin app (separate APK, admin Google accounts only).
class AdminHome extends StatefulWidget {
  const AdminHome({super.key});
  @override
  State<AdminHome> createState() => _AdminHomeState();
}

/// Counts for the badges (Verify, Support). Refreshed by the dashboard.
final adminCounts = ValueNotifier<Map<String, dynamic>>({});

class _AdminHomeState extends State<AdminHome> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    _counts();
  }

  Future<void> _counts() async {
    try {
      adminCounts.value = Map<String, dynamic>.from(await Api.get('/admin/stats'));
    } catch (_) {}
  }

  Widget _item(int i, IconData icon, String label, {int badge = 0}) {
    final on = tab == i;
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() => tab = i);
          _counts();
        },
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Stack(clipBehavior: Clip.none, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 52,
              height: 30,
              decoration: BoxDecoration(color: on ? C.mint : Colors.transparent, borderRadius: BorderRadius.circular(15)),
              child: Icon(icon, size: 22, color: on ? C.green : const Color(0xFF64748B)),
            ),
            if (badge > 0)
              Positioned(
                right: 4,
                top: -4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(color: C.red, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white, width: 1.5)),
                  child: Text(badge > 9 ? '9+' : '$badge', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                ),
              ),
          ]),
          const SizedBox(height: 3),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? C.green : const Color(0xFF64748B))),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [_Dashboard(onGo: (i) => setState(() => tab = i)), const _Verify(), const _Reports(), const _Users(), const _Promote()];
    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: ValueListenableBuilder(
        valueListenable: adminCounts,
        builder: (context, cnt, _) => Container(
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: C.line))),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 66,
              child: Row(children: [
                _item(0, Icons.home_outlined, 'Home'),
                _item(1, Icons.verified_user_outlined, 'Verify', badge: ((cnt['pendingDrivers'] ?? 0) as int) + ((cnt['pendingIds'] ?? 0) as int)),
                _item(2, Icons.flag_outlined, 'Reports', badge: (cnt['openReports'] ?? 0) as int),
                _item(3, Icons.people_outline, 'Users'),
                _item(4, Icons.campaign_outlined, 'Promote'),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Support (with unread badge) sits in every admin page's top bar.
class _SupportButton extends StatelessWidget {
  const _SupportButton();
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: adminCounts,
        builder: (context, cnt, _) {
          final n = (cnt['supportWaiting'] ?? 0) as int;
          return IconButton(
            tooltip: 'Support',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _SupportThreads(pushed: true))),
            icon: Badge(isLabelVisible: n > 0, label: Text('$n'), child: const Icon(Icons.headset_mic_outlined)),
          );
        },
      );
}

PreferredSizeWidget _bar(String title, {List<Widget>? actions, bool back = false, PreferredSizeWidget? bottom}) => AppBar(
      backgroundColor: C.ink,
      foregroundColor: Colors.white,
      titleTextStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white),
      automaticallyImplyLeading: back,
      title: Row(children: [if (!back) ...[const HopLogo(size: 32), const SizedBox(width: 10)], Text(title)]),
      actions: [...?actions, if (!back) const _SupportButton()],
      bottom: bottom,
    );

class _Dashboard extends StatefulWidget {
  final ValueChanged<int> onGo;
  const _Dashboard({required this.onGo});
  @override
  State<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<_Dashboard> {
  Key k = UniqueKey();
  @override
  Widget build(BuildContext context) {
    Widget stat(String n, String l, {Color c = C.ink, Color bg = Colors.white, VoidCallback? onTap}) => Expanded(
          child: CardBox(
            color: bg,
            onTap: onTap,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(n, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: c)),
              Text(l, style: const TextStyle(fontSize: 12, color: C.muted)),
            ]),
          ),
        );
    return Scaffold(
      appBar: _bar('HopHop Admin', actions: [
        IconButton(
          tooltip: 'Log out',
          icon: const Icon(Icons.logout),
          onPressed: () async {
            if (await confirm(context, 'Log out?', 'You will need to log in again.', ok: 'Log out')) Session.i.logout();
          },
        ),
      ]),
      body: Loader<Map<String, dynamic>>(
        key: k,
        load: () async {
          final r = Map<String, dynamic>.from(await Api.get('/admin/stats'));
          adminCounts.value = r;
          return r;
        },
        builder: (context, s, reload) => RefreshIndicator(
          onRefresh: reload,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [stat('${s['users']}', 'Total users'), const SizedBox(width: 12), stat('${s['activeRides']}', 'Active rides')]),
            const SizedBox(height: 12),
            Row(children: [
              stat('${s['bookingsToday']}', 'Bookings today'),
              const SizedBox(width: 12),
              stat('${s['pendingDrivers']}', 'Drivers to verify', c: const Color(0xFFB45309), bg: C.amberBg, onTap: () => widget.onGo(1)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              stat('${s['pendingIds'] ?? 0}', 'IDs to verify', c: const Color(0xFFB45309), bg: C.amberBg, onTap: () => widget.onGo(1)),
              const SizedBox(width: 12),
              stat('${s['liveAds'] ?? 0}', 'Live ads', c: C.green, onTap: () => widget.onGo(4)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              stat('${s['openReports']}', 'Open reports', c: C.red, onTap: () => widget.onGo(2)),
              const SizedBox(width: 12),
              stat('${s['supportWaiting']}', 'Support waiting', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _SupportThreads(pushed: true)))),
            ]),
            if ((s['pendingDrivers'] as int) > 0 && s['oldestPending'] != null) ...[
              const SizedBox(height: 12),
              InfoBox('Oldest driver request: ${timeAgo(s['oldestPending'] as String)}', icon: Icons.schedule, bg: C.amberBg, fg: C.amber),
            ],
            const SizedBox(height: 16),
            Text('Logged in as ${Session.i.me?['email'] ?? ''}', style: const TextStyle(fontSize: 12, color: C.muted)),
          ]),
        ),
      ),
    );
  }
}

/// Verify tab: driver documents and member ID checks.
class _Verify extends StatelessWidget {
  const _Verify();
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: _bar('Verify'),
        body: const Column(children: [
          Material(
            color: C.ink,
            child: TabBar(
              labelColor: C.yellow,
              unselectedLabelColor: Colors.white70,
              indicatorColor: C.yellow,
              tabs: [Tab(text: 'Drivers'), Tab(text: 'Member IDs')],
            ),
          ),
          Expanded(child: TabBarView(children: [_Drivers(), _Ids()])),
        ]),
      ),
    );
  }
}

class _Ids extends StatefulWidget {
  const _Ids();
  @override
  State<_Ids> createState() => _IdsState();
}

class _IdsState extends State<_Ids> {
  String status = 'pending';
  Key k = UniqueKey();
  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Wrap(spacing: 8, children: [
          for (final s in ['pending', 'approved', 'rejected'])
            SelectChip(s[0].toUpperCase() + s.substring(1), on: status == s, onTap: () => setState(() {
                  status = s;
                  k = UniqueKey();
                })),
        ]),
      ),
      Expanded(
        child: Loader<List>(
          key: k,
          load: () async => (await Api.get('/admin/ids?status=$status'))['members'] as List,
          builder: (context, list, reload) {
            if (list.isEmpty) return const EmptyView(icon: Icons.badge_outlined, title: 'Nothing here');
            return RefreshIndicator(
              onRefresh: reload,
              child: ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, __) => const Divider(indent: 72),
                itemBuilder: (c, i) {
                  final d = list[i];
                  return ListTile(
                    leading: Avatar(photo: d['photo'] as String?, name: (d['name'] ?? '') as String),
                    title: Text((d['name'] ?? '') as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${(d['type'] ?? '').toString().toUpperCase()} · ${d['phone'] ?? ''}\nSent ${timeAgo((d['submittedAt'] ?? '') as String)}'),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => _IdReview(userId: d['id'] as String)));
                      setState(() => k = UniqueKey());
                    },
                  );
                },
              ),
            );
          },
        ),
      ),
    ]);
  }
}

class _IdReview extends StatelessWidget {
  final String userId;
  const _IdReview({required this.userId});
  @override
  Widget build(BuildContext context) {
    return Loader<Map<String, dynamic>>(
      load: () async => Map<String, dynamic>.from(await Api.get('/admin/ids/$userId')),
      builder: (context, d, reload) {
        final u = Map<String, dynamic>.from(d['user']);
        final files = Map<String, dynamic>.from(d['files'] ?? {});
        final status = (u['status'] ?? 'none') as String;
        Widget img(String key, String label) => files[key] == null
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _Zoom(url: files[key] as String, title: label))),
                    child: ClipRRect(borderRadius: BorderRadius.circular(12), child: AuthImage(files[key] as String, height: 200)),
                  ),
                ]),
              );
        return Scaffold(
          appBar: AppBar(title: const Text('Verify member ID')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            CardBox(
              child: Row(children: [
                Avatar(photo: u['photo'] as String?, name: (u['name'] ?? '') as String, size: 60),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text((u['name'] ?? '') as String, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text('+91 ${u['phone'] ?? ''}', style: const TextStyle(color: C.muted)),
                    Text('${u['email'] ?? ''}', style: const TextStyle(fontSize: 12, color: C.muted)),
                    Text('${u['gender'] ?? ''} · age ${u['age'] ?? '-'} · ${(u['type'] ?? '').toString().toUpperCase()} · $status', style: const TextStyle(fontSize: 12, color: C.muted)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            const InfoBox('Check: name and age match the profile · selfie face matches the ID photo and profile photo · photo is clear and not edited.', icon: Icons.checklist),
            const SizedBox(height: 12),
            img('id_front', 'ID front'),
            img('id_back', 'ID back'),
            img('id_selfie', 'Selfie'),
          ]),
          bottomNavigationBar: status != 'pending'
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Row(children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(foregroundColor: C.red, side: const BorderSide(color: Color(0xFFFCA5A5), width: 1.5)),
                          onPressed: () async {
                            final note = await askText(context, 'Reject', hint: 'e.g. Photo is blurry, please take it again');
                            if (note == null || !context.mounted) return;
                            if (await act(context, () => Api.post('/admin/ids/$userId/reject', {'note': note})) && context.mounted) Navigator.pop(context);
                          },
                          child: const Text('Reject'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            if (!await confirm(context, 'Approve ID?', 'The member gets the Verified ID badge.', ok: 'Approve')) return;
                            if (!context.mounted) return;
                            if (await act(context, () => Api.post('/admin/ids/$userId/approve')) && context.mounted) Navigator.pop(context);
                          },
                          icon: const Icon(Icons.check),
                          label: const Text('Approve'),
                        ),
                      ),
                    ]),
                  ),
                ),
        );
      },
    );
  }
}

class _Drivers extends StatefulWidget {
  const _Drivers();
  @override
  State<_Drivers> createState() => _DriversState();
}

class _DriversState extends State<_Drivers> {
  String status = 'pending';
  Key k = UniqueKey();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Wrap(spacing: 8, children: [
            for (final s in ['pending', 'approved', 'rejected'])
              SelectChip(s[0].toUpperCase() + s.substring(1), on: status == s, onTap: () => setState(() {
                    status = s;
                    k = UniqueKey();
                  })),
          ]),
        ),
        Expanded(
          child: Loader<List>(
            key: k,
            load: () async => (await Api.get('/admin/drivers?status=$status'))['drivers'] as List,
            builder: (context, list, reload) {
              if (list.isEmpty) return const EmptyView(icon: Icons.verified_user_outlined, title: 'Nothing here');
              return RefreshIndicator(
                onRefresh: reload,
                child: ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(indent: 72),
                  itemBuilder: (c, i) {
                    final d = list[i];
                    return ListTile(
                      leading: Avatar(photo: d['photo'] as String?, name: (d['name'] ?? '') as String),
                      title: Text((d['name'] ?? '') as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${d['phone'] ?? ''} · ${d['car'] ?? ''}\nSent ${timeAgo((d['submittedAt'] ?? '') as String)}'),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => _DriverReview(userId: d['id'] as String)));
                        setState(() => k = UniqueKey());
                      },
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

class _DriverReview extends StatelessWidget {
  final String userId;
  const _DriverReview({required this.userId});
  @override
  Widget build(BuildContext context) {
    return Loader<Map<String, dynamic>>(
      load: () async => Map<String, dynamic>.from(await Api.get('/admin/drivers/$userId')),
      builder: (context, d, reload) {
        final u = Map<String, dynamic>.from(d['user']);
        final docs = d['docs'] == null ? <String, dynamic>{} : Map<String, dynamic>.from(d['docs']);
        final files = Map<String, dynamic>.from(d['files'] ?? {});
        final status = u['status'] as String;
        Widget kv(String k, String? v) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [Expanded(child: Text(k, style: const TextStyle(color: C.muted))), Text(v ?? '-', style: const TextStyle(fontWeight: FontWeight.w700))]),
            );
        Widget doc(String key, String label) => files[key] == null
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _Zoom(url: files[key] as String, title: label))),
                    child: ClipRRect(borderRadius: BorderRadius.circular(12), child: AuthImage(files[key] as String, height: 180)),
                  ),
                ]),
              );
        return Scaffold(
          appBar: AppBar(title: const Text('Verify driver')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            CardBox(
              child: Row(children: [
                Avatar(photo: u['photo'] as String?, name: (u['name'] ?? '') as String, size: 60),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text((u['name'] ?? '') as String, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text('+91 ${u['phone'] ?? ''}', style: const TextStyle(color: C.muted)),
                    Text('${u['email'] ?? ''}', style: const TextStyle(fontSize: 12, color: C.muted)),
                    Text('${u['gender'] ?? ''} · age ${u['age'] ?? '-'} · status $status', style: const TextStyle(fontSize: 12, color: C.muted)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            CardBox(
              child: Column(children: [
                kv('Aadhaar', 'XXXX XXXX ${docs['aadhaarLast4'] ?? ''}'),
                kv('PAN', docs['pan'] as String?),
                kv('DL number', docs['dlNumber'] as String?),
                kv('Car', '${docs['carModel'] ?? ''} · ${docs['carColor'] ?? ''}'),
                kv('Vehicle number', docs['carNumber'] as String?),
              ]),
            ),
            const SizedBox(height: 12),
            const InfoBox('Check: name same on Aadhaar, PAN and DL · face matches profile photo · DL is valid · Aadhaar is masked (only last 4 digits).', icon: Icons.checklist),
            const SizedBox(height: 12),
            doc('aadhaar_front', 'Aadhaar front'),
            doc('aadhaar_back', 'Aadhaar back'),
            doc('pan', 'PAN card'),
            doc('dl_front', 'DL front'),
            doc('dl_back', 'DL back'),
            doc('rc', 'RC'),
          ]),
          bottomNavigationBar: status == 'rejected'
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: status == 'approved'
                        ? OutlinedButton(
                            style: OutlinedButton.styleFrom(foregroundColor: C.red, side: const BorderSide(color: Color(0xFFFCA5A5), width: 1.5)),
                            onPressed: () async {
                              final note = await askText(context, 'Remove driver access', hint: 'Reason shown to the driver');
                              if (note == null || !context.mounted) return;
                              if (await act(context, () => Api.post('/admin/drivers/$userId/revoke', {'note': note})) && context.mounted) Navigator.pop(context);
                            },
                            child: const Text('Remove driver access'),
                          )
                        : Row(children: [
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(foregroundColor: C.red, side: const BorderSide(color: Color(0xFFFCA5A5), width: 1.5)),
                                onPressed: () async {
                                  final note = await askText(context, 'Reject', hint: 'e.g. DL photo is blurry, please re-upload');
                                  if (note == null || !context.mounted) return;
                                  if (await act(context, () => Api.post('/admin/drivers/$userId/reject', {'note': note})) && context.mounted) Navigator.pop(context);
                                },
                                child: const Text('Reject'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () async {
                                  if (!await confirm(context, 'Approve driver?', 'They will be able to offer rides.', ok: 'Approve')) return;
                                  if (!context.mounted) return;
                                  if (await act(context, () => Api.post('/admin/drivers/$userId/approve')) && context.mounted) Navigator.pop(context);
                                },
                                icon: const Icon(Icons.check),
                                label: const Text('Approve'),
                              ),
                            ),
                          ]),
                  ),
                ),
        );
      },
    );
  }
}

class _Zoom extends StatelessWidget {
  final String url;
  final String title;
  const _Zoom({required this.url, required this.title});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text(title, style: const TextStyle(color: Colors.white))),
        body: InteractiveViewer(maxScale: 6, child: Center(child: AuthImage(url, fit: BoxFit.contain))),
      );
}

class _Reports extends StatefulWidget {
  const _Reports();
  @override
  State<_Reports> createState() => _ReportsState();
}

class _ReportsState extends State<_Reports> {
  bool all = false;
  Key k = UniqueKey();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _bar('Reports', actions: [
        TextButton(
          onPressed: () => setState(() {
            all = !all;
            k = UniqueKey();
          }),
          child: Text(all ? 'Open only' : 'Show all', style: const TextStyle(color: C.yellow)),
        ),
      ]),
      body: Loader<List>(
        key: k,
        load: () async => (await Api.get('/admin/reports${all ? '?status=all' : ''}'))['reports'] as List,
        builder: (context, list, reload) {
          if (list.isEmpty) return const EmptyView(icon: Icons.flag_outlined, title: 'No reports');
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (c, i) {
                final r = list[i];
                return CardBox(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Icon(Icons.flag, color: C.red, size: 20),
                      const SizedBox(width: 8),
                      Expanded(child: Text(r['reason'] as String, style: const TextStyle(fontWeight: FontWeight.w700))),
                      Pill(r['status'] as String, bg: r['status'] == 'new' ? const Color(0xFFFEE2E2) : C.amberBg, fg: r['status'] == 'new' ? const Color(0xFFB91C1C) : C.amber),
                    ]),
                    const SizedBox(height: 6),
                    Text('Against: ${r['against']['name']} · by ${r['reporter']['name']} · ${timeAgo(r['at'] as String)}', style: const TextStyle(fontSize: 12, color: C.muted)),
                    if ((r['details'] as String? ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(r['details'] as String)),
                    if (r['note'] != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Note: ${r['note']}', style: const TextStyle(fontStyle: FontStyle.italic))),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, children: [
                      SelectChip('Open user', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _UserDetail(userId: r['against']['id'] as String)))),
                      if (r['status'] != 'checking')
                        SelectChip('Checking', onTap: () async {
                          if (await act(context, () => Api.post('/admin/reports/${r['id']}', {'status': 'checking'}))) setState(() => k = UniqueKey());
                        }),
                      if (r['status'] != 'closed')
                        SelectChip('Close', onTap: () async {
                          final note = await askText(context, 'Close report', hint: 'What was done?');
                          if (!context.mounted) return;
                          if (await act(context, () => Api.post('/admin/reports/${r['id']}', {'status': 'closed', 'note': note ?? ''}))) setState(() => k = UniqueKey());
                        }),
                    ]),
                  ]),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _Users extends StatefulWidget {
  const _Users();
  @override
  State<_Users> createState() => _UsersState();
}

class _UsersState extends State<_Users> {
  String q = '';
  Key k = UniqueKey();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _bar('Users'),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            decoration: const InputDecoration(hintText: 'Search name, email or mobile', prefixIcon: Icon(Icons.search)),
            onSubmitted: (v) => setState(() {
              q = v.trim();
              k = UniqueKey();
            }),
          ),
        ),
        Expanded(
          child: Loader<List>(
            key: k,
            load: () async => (await Api.get('/admin/users?q=${Uri.encodeQueryComponent(q)}'))['users'] as List,
            builder: (context, list, reload) => ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(indent: 72),
              itemBuilder: (c, i) {
                final u = list[i];
                return ListTile(
                  leading: Avatar(photo: u['photo'] as String?, name: u['name'] as String),
                  title: Text(u['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${u['phone'] ?? '-'} · ${u['email'] ?? ''}'),
                  trailing: u['blocked'] == true ? const Pill('Blocked', bg: Color(0xFFFEE2E2), fg: Color(0xFFB91C1C)) : null,
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => _UserDetail(userId: u['id'] as String)));
                    setState(() => k = UniqueKey());
                  },
                );
              },
            ),
          ),
        ),
      ]),
    );
  }
}

class _UserDetail extends StatefulWidget {
  final String userId;
  const _UserDetail({required this.userId});
  @override
  State<_UserDetail> createState() => _UserDetailState();
}

class _UserDetailState extends State<_UserDetail> {
  Key k = UniqueKey();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('User')),
      body: Loader<Map<String, dynamic>>(
        key: k,
        load: () async => Map<String, dynamic>.from(await Api.get('/admin/users/${widget.userId}')),
        builder: (context, d, reload) {
          final u = Map<String, dynamic>.from(d['user']);
          final blocked = u['blocked'] == true;
          return ListView(padding: const EdgeInsets.all(16), children: [
            CardBox(
              child: Column(children: [
                Avatar(photo: u['photo'] as String?, name: u['name'] as String, size: 72),
                const SizedBox(height: 8),
                Text(u['name'] as String, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                Text('+91 ${u['phone'] ?? '-'} · ${u['email'] ?? ''}', style: const TextStyle(color: C.muted, fontSize: 13)),
                Text('${u['gender'] ?? ''} · DOB ${u['dob'] ?? '-'} · driver ${u['driverStatus']}', style: const TextStyle(color: C.muted, fontSize: 12)),
                Stars(rating: u['rating'] as num?, count: (u['ratingCount'] ?? 0) as int),
                Text('Rides offered ${d['ridesOffered']} · bookings ${d['bookingsMade']}', style: const TextStyle(fontSize: 12)),
                Text('Joined ${timeAgo((u['createdAt'] ?? '') as String)} · last seen ${timeAgo((u['lastSeen'] ?? '') as String)}', style: const TextStyle(fontSize: 12, color: C.muted)),
              ]),
            ),
            const SizedBox(height: 12),
            const SectionTitle('Reports against this user'),
            for (final r in d['reports'] as List) ListTile(dense: true, leading: const Icon(Icons.flag, color: C.red), title: Text(r['reason'] as String), subtitle: Text('${r['status']} · ${timeAgo(r['created_at'] as String)}')),
            if ((d['reports'] as List).isEmpty) const Text('None', style: TextStyle(color: C.muted)),
            const SizedBox(height: 16),
            if (u['driverStatus'] == 'approved' || u['driverStatus'] == 'pending')
              OutlinedButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _DriverReview(userId: widget.userId))), child: const Text('Driver documents')),
            const SizedBox(height: 10),
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: blocked ? C.green : C.red, side: BorderSide(color: blocked ? C.green : const Color(0xFFFCA5A5), width: 1.5)),
              onPressed: () async {
                if (!await confirm(context, blocked ? 'Unblock user?' : 'Block user?', blocked ? 'They can use HopHop again.' : 'Their rides and bookings will be cancelled and they cannot log in.', ok: blocked ? 'Unblock' : 'Block', danger: !blocked)) return;
                if (!context.mounted) return;
                if (await act(context, () => Api.post('/admin/users/${widget.userId}/block', {'blocked': !blocked}))) setState(() => k = UniqueKey());
              },
              child: Text(blocked ? 'Unblock user' : 'Block user'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _SupportThread(userId: widget.userId, name: u['name'] as String))), child: const Text('Message this user')),
          ]);
        },
      ),
    );
  }
}

class _SupportThreads extends StatefulWidget {
  final bool pushed;
  const _SupportThreads({this.pushed = false});
  @override
  State<_SupportThreads> createState() => _SupportThreadsState();
}

class _SupportThreadsState extends State<_SupportThreads> {
  Key k = UniqueKey();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _bar('Support', back: widget.pushed),
      body: Loader<List>(
        key: k,
        load: () async => (await Api.get('/admin/support'))['threads'] as List,
        builder: (context, list, reload) {
          if (list.isEmpty) return const EmptyView(icon: Icons.support_agent, title: 'No messages yet');
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(indent: 72),
              itemBuilder: (c, i) {
                final x = list[i];
                final unread = (x['unread'] ?? 0) as int;
                return ListTile(
                  leading: Avatar(photo: x['photo'] as String?, name: (x['name'] ?? '') as String),
                  title: Text((x['name'] ?? '') as String, style: TextStyle(fontWeight: unread > 0 ? FontWeight.w700 : FontWeight.w500)),
                  subtitle: Text((x['lastText'] ?? '') as String, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: unread > 0
                      ? CircleAvatar(radius: 12, backgroundColor: C.red, child: Text('$unread', style: const TextStyle(color: Colors.white, fontSize: 11)))
                      : Text(timeAgo((x['lastAt'] ?? '') as String), style: const TextStyle(fontSize: 11, color: C.muted)),
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => _SupportThread(userId: x['userId'] as String, name: (x['name'] ?? '') as String)));
                    setState(() => k = UniqueKey());
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _SupportThread extends StatefulWidget {
  final String userId;
  final String name;
  const _SupportThread({required this.userId, required this.name});
  @override
  State<_SupportThread> createState() => _SupportThreadState();
}

class _SupportThreadState extends State<_SupportThread> {
  final ctl = TextEditingController();
  Key k = UniqueKey();
  bool sending = false;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: Column(children: [
        Expanded(
          child: Loader<List>(
            key: k,
            load: () async => (await Api.get('/admin/support/${widget.userId}'))['messages'] as List,
            builder: (context, msgs, reload) => ListView(padding: const EdgeInsets.all(16), children: [
              for (final m in msgs)
                Align(
                  alignment: m['fromSupport'] == true ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
                    decoration: BoxDecoration(color: m['fromSupport'] == true ? C.mint : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFEAEFEC))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m['text'] as String),
                      Text(timeAgo(m['at'] as String), style: const TextStyle(fontSize: 11, color: C.muted)),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(children: [
              Expanded(child: TextField(controller: ctl, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Reply as HopHop support…'))),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: C.green),
                onPressed: sending
                    ? null
                    : () async {
                        final text = ctl.text.trim();
                        if (text.isEmpty) return;
                        setState(() => sending = true);
                        if (await act(context, () => Api.post('/admin/support/${widget.userId}', {'text': text}))) {
                          ctl.clear();
                          setState(() => k = UniqueKey());
                        }
                        if (mounted) setState(() => sending = false);
                      },
                icon: const Icon(Icons.send_rounded, color: Colors.white),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

// ---------------- Promote: Ads + Festival themes ----------------
class _Promote extends StatelessWidget {
  const _Promote();
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: _bar(
          'Promote',
          bottom: const TabBar(
            labelColor: C.yellow,
            unselectedLabelColor: Colors.white70,
            indicatorColor: C.yellow,
            labelStyle: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700),
            tabs: [Tab(text: 'Ads'), Tab(text: 'Festival themes')],
          ),
        ),
        body: const TabBarView(children: [_AdsTab(), _FestivalTab()]),
      ),
    );
  }
}

class _AdsTab extends StatefulWidget {
  const _AdsTab();
  @override
  State<_AdsTab> createState() => _AdsTabState();
}

class _AdsTabState extends State<_AdsTab> {
  Key k = UniqueKey();

  Future<void> _open([Map<String, dynamic>? ad]) async {
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => _AdForm(ad: ad)));
    if (ok == true) setState(() => k = UniqueKey());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: C.yellow,
        foregroundColor: C.ink,
        onPressed: () => _open(),
        icon: const Icon(Icons.add),
        label: const Text('New ad', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Loader<List>(
        key: k,
        load: () async => (await Api.get('/admin/ads'))['ads'] as List,
        builder: (context, list, reload) {
          if (list.isEmpty) return const EmptyView(icon: Icons.campaign_outlined, title: 'No ads yet', body: 'Tap "New ad" to show a banner on the Home screen.');
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 100), children: [
              const Text('Banners on the Home screen of the HopHop app. Changes reach open apps within a minute.', style: TextStyle(color: C.muted, fontSize: 13)),
              const SizedBox(height: 10),
              for (final a in list) _card(Map<String, dynamic>.from(a)),
            ]),
          );
        },
      ),
    );
  }

  Widget _card(Map<String, dynamic> a) {
    final state = a['state'] as String;
    final (Color bg, Color fg) = switch (state) {
      'live' => (C.mint, C.green),
      'scheduled' => (C.amberBg, C.amber),
      _ => (const Color(0xFFF1F5F9), C.muted),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: CardBox(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AdBanner(a),
          const SizedBox(height: 8),
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
              child: Text(state[0].toUpperCase() + state.substring(1), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text('${a['startDate'] ?? 'Now'} → ${a['endDate'] ?? 'No end'} · ${a['views']} views · ${a['taps']} taps · ${a['audience']}',
                  style: const TextStyle(fontSize: 11, color: C.muted)),
            ),
            Switch(
              value: a['active'] == true,
              activeThumbColor: Colors.white,
              activeTrackColor: C.brand,
              onChanged: (v) async {
                if (await act(context, () => Api.post('/admin/ads/${a['id']}/active', {'active': v}))) setState(() => k = UniqueKey());
              },
            ),
          ]),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: () => _open(a), icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Edit'))),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _preview(context, a),
                icon: const Icon(Icons.visibility_outlined, size: 18),
                label: const Text('Preview'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: 'Delete',
              style: IconButton.styleFrom(side: const BorderSide(color: Color(0xFFFCA5A5))),
              icon: const Icon(Icons.delete_outline, color: C.red),
              onPressed: () async {
                if (!await confirm(context, 'Delete this ad?', 'It disappears from everyone\'s app within a minute.', ok: 'Delete', danger: true)) return;
                if (mounted && await act(context, () => Api.delete('/admin/ads/${a['id']}'))) setState(() => k = UniqueKey());
              },
            ),
          ]),
        ]),
      ),
    );
  }
}

void _preview(BuildContext context, Map a, {Uint8List? local}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: C.bg,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('How passengers see it', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 12),
          AdBanner(a, localImage: local),
          const SizedBox(height: 10),
          Text(
            a['action'] == 'offer' ? 'Button opens: Offer a ride' : a['action'] == 'link' ? 'Button opens: ${a['link'] ?? ''}' : 'Button opens: the From place picker to search rides',
            style: const TextStyle(fontSize: 12, color: C.muted),
          ),
        ]),
      ),
    ),
  );
}

class _AdForm extends StatefulWidget {
  final Map<String, dynamic>? ad;
  const _AdForm({this.ad});
  @override
  State<_AdForm> createState() => _AdFormState();
}

class _AdFormState extends State<_AdForm> {
  late final Map<String, dynamic> a0 = widget.ad ?? {};
  late final title = TextEditingController(text: (a0['title'] ?? '') as String);
  late final subtitle = TextEditingController(text: (a0['subtitle'] ?? '') as String);
  late final cta = TextEditingController(text: (a0['cta'] ?? '') as String);
  late final link = TextEditingController(text: (a0['link'] ?? '') as String);
  late String color = (a0['color'] ?? 'green') as String;
  late String action = (a0['action'] ?? 'search') as String;
  late String audience = (a0['audience'] ?? 'all') as String;
  late String? start = a0['startDate'] as String?;
  late String? end = a0['endDate'] as String?;
  late String? oldImage = a0['image'] as String?;
  String? imageB64;
  Uint8List? imageBytes;
  bool removeImage = false;
  bool busy = false;

  Map<String, dynamic> get _preview => {
        'title': title.text,
        'subtitle': subtitle.text,
        'cta': cta.text,
        'color': color,
        'action': action,
        'image': removeImage ? null : oldImage,
      };

  Future<String?> _date(String? cur) async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: cur != null ? DateTime.parse(cur) : now, firstDate: now.subtract(const Duration(days: 1)), lastDate: now.add(const Duration(days: 365)));
    return d == null ? cur : ymd(d);
  }

  @override
  Widget build(BuildContext context) {
    Widget chips(List<(String, String)> opts, String value, ValueChanged<String> on) =>
        Wrap(spacing: 8, runSpacing: 8, children: [for (final o in opts) SelectChip(o.$2, on: value == o.$1, onTap: () => setState(() => on(o.$1)))]);
    final hasImg = imageBytes != null || (!removeImage && oldImage != null);
    return Scaffold(
      appBar: AppBar(title: Text(widget.ad == null ? 'New ad' : 'Edit ad')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('LIVE PREVIEW – exactly as passengers see it', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.muted, letterSpacing: 0.5)),
        const SizedBox(height: 8),
        AdBanner(_preview, localImage: imageBytes),
        const SizedBox(height: 16),
        const FieldLabel('Banner image (optional)'),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                final b = await pickPhotoBase64(context, allowCamera: false);
                if (b != null) {
                  setState(() {
                    imageB64 = b;
                    imageBytes = base64Decode(b);
                    removeImage = false;
                  });
                }
              },
              icon: Icon(hasImg ? Icons.check_circle : Icons.add_photo_alternate_outlined, color: C.green),
              label: Text(hasImg ? 'Change image' : 'Choose image'),
            ),
          ),
          if (hasImg) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => setState(() {
                imageB64 = null;
                imageBytes = null;
                removeImage = true;
              }),
              child: const Text('Remove', style: TextStyle(color: C.red)),
            ),
          ],
        ]),
        const SizedBox(height: 12),
        const FieldLabel('Title'),
        TextField(controller: title, maxLength: 60, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Weekend trip to Nainital?', counterText: '')),
        const SizedBox(height: 12),
        const FieldLabel('Subtitle'),
        TextField(controller: subtitle, maxLength: 120, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Share the ride and save', counterText: '')),
        const SizedBox(height: 12),
        const FieldLabel('Colour'),
        Wrap(spacing: 10, children: [
          for (final e in adColors.entries)
            GestureDetector(
              onTap: () => setState(() => color = e.key),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(gradient: LinearGradient(colors: e.value), shape: BoxShape.circle, border: Border.all(color: color == e.key ? C.ink : Colors.transparent, width: 3)),
              ),
            ),
        ]),
        const SizedBox(height: 14),
        const FieldLabel('Button opens'),
        chips([('search', 'Find rides (From/To)'), ('offer', 'Offer ride'), ('link', 'Website link')], action, (v) => action = v),
        if (action == 'link') ...[
          const SizedBox(height: 10),
          TextField(controller: link, keyboardType: TextInputType.url, decoration: const InputDecoration(hintText: 'https://…')),
        ],
        const SizedBox(height: 12),
        const FieldLabel('Button text (optional)'),
        TextField(controller: cta, maxLength: 24, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Find rides', counterText: '')),
        const SizedBox(height: 12),
        const FieldLabel('Show from – to'),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () async { final d = await _date(start); setState(() => start = d); }, child: Text(start ?? 'From today'))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton(onPressed: () async { final d = await _date(end); setState(() => end = d); }, child: Text(end ?? 'No end date'))),
        ]),
        const SizedBox(height: 14),
        const FieldLabel('Show to'),
        chips([('all', 'Everyone'), ('passengers', 'Passengers'), ('drivers', 'Drivers')], audience, (v) => audience = v),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: busy
              ? null
              : () async {
                  setState(() => busy = true);
                  final body = {
                    'title': title.text.trim(),
                    'subtitle': subtitle.text.trim(),
                    'cta': cta.text.trim(),
                    'color': color,
                    'action': action,
                    if (action == 'link') 'link': link.text.trim(),
                    if (start != null) 'startDate': start,
                    if (end != null) 'endDate': end,
                    'audience': audience,
                    if (imageB64 != null) 'imageBase64': imageB64,
                    if (removeImage) 'removeImage': true,
                  };
                  final ok = await act(context, () => widget.ad == null ? Api.post('/admin/ads', body) : Api.put('/admin/ads/${widget.ad!['id']}', body));
                  if (!mounted) return;
                  setState(() => busy = false);
                  if (ok) Navigator.pop(context, true);
                },
          child: Text(widget.ad == null ? 'Publish ad' : 'Save changes'),
        ),
      ]),
    );
  }
}

class _FestivalTab extends StatefulWidget {
  const _FestivalTab();
  @override
  State<_FestivalTab> createState() => _FestivalTabState();
}

class _FestivalTabState extends State<_FestivalTab> {
  Key k = UniqueKey();
  String? sel;

  @override
  Widget build(BuildContext context) {
    return Loader<Map<String, dynamic>>(
      key: k,
      load: () async => Map<String, dynamic>.from(await Api.get('/admin/festivals')),
      builder: (context, d, reload) {
        final list = List<Map<String, dynamic>>.from((d['festivals'] as List).map((e) => Map<String, dynamic>.from(e)));
        sel ??= (list.firstWhere((f) => f['enabled'] == true, orElse: () => list.first))['key'] as String;
        final f = list.firstWhere((x) => x['key'] == sel);
        return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 30), children: [
          const Text('Decorate the HopHop app for a festival. Only one theme runs at a time; the app goes back to normal after the end date.',
              style: TextStyle(color: C.muted, fontSize: 13)),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.25,
            children: [
              for (final x in list)
                GestureDetector(
                  onTap: () => setState(() => sel = x['key'] as String),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: sel == x['key'] ? C.brand : C.line, width: 2),
                      boxShadow: sel == x['key'] ? const [BoxShadow(color: Color(0x330E9F6E), blurRadius: 0, spreadRadius: 3)] : null,
                      color: Colors.white,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: FestiveBackground(style: festivals[x['key']]!, animate: sel == x['key'])),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                        child: Row(children: [
                          Expanded(
                            child: Text('${festivals[x['key']]!.emoji} ${festivals[x['key']]!.name}',
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          ),
                          if (x['state'] != 'off') _state(x['state'] as String),
                        ]),
                      ),
                    ]),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _FestivalEditor(key: ValueKey(f['key']), f: f, onSaved: () => setState(() => k = UniqueKey())),
        ]);
      },
    );
  }

  Widget _state(String s) {
    final (Color bg, Color fg) = switch (s) {
      'live' => (C.mint, C.green),
      'scheduled' => (C.amberBg, C.amber),
      _ => (const Color(0xFFF1F5F9), C.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(s[0].toUpperCase() + s.substring(1), style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}

class _FestivalEditor extends StatefulWidget {
  final Map<String, dynamic> f;
  final VoidCallback onSaved;
  const _FestivalEditor({super.key, required this.f, required this.onSaved});
  @override
  State<_FestivalEditor> createState() => _FestivalEditorState();
}

class _FestivalEditorState extends State<_FestivalEditor> {
  late String? start = widget.f['startDate'] as String?;
  late String? end = widget.f['endDate'] as String?;
  late bool lights = widget.f['lights'] != false;
  late bool greeting = widget.f['greeting'] != false;
  late bool enabled = widget.f['enabled'] == true;
  bool busy = false;

  Future<String?> _date(String? cur) async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: cur != null ? DateTime.parse(cur) : now, firstDate: now.subtract(const Duration(days: 1)), lastDate: now.add(const Duration(days: 400)));
    return d == null ? cur : ymd(d);
  }

  Future<void> _save(bool on) async {
    setState(() => busy = true);
    final ok = await act(
      context,
      () => Api.put('/admin/festivals/${widget.f['key']}', {'enabled': on, 'startDate': start, 'endDate': end, 'lights': lights, 'greeting': greeting}),
    );
    if (!mounted) return;
    setState(() {
      busy = false;
      if (ok) enabled = on;
    });
    if (ok) {
      toast(context, on ? 'Theme saved. Apps update within a minute.' : 'Theme switched off');
      widget.onSaved();
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = festivals[widget.f['key']]!;
    return CardBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${st.emoji} ${st.name}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        const FieldLabel('Show from – to'),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () async { final d = await _date(start); setState(() => start = d); }, child: Text(start ?? 'From today'))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton(onPressed: () async { final d = await _date(end); setState(() => end = d); }, child: Text(end ?? 'No end date'))),
        ]),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: lights,
          activeThumbColor: Colors.white,
          activeTrackColor: C.brand,
          onChanged: (v) => setState(() => lights = v),
          title: const Text('Lights & sparkle animation', style: TextStyle(fontSize: 14)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: greeting,
          activeThumbColor: Colors.white,
          activeTrackColor: C.brand,
          onChanged: (v) => setState(() => greeting = v),
          title: const Text('Festival greeting on Home', style: TextStyle(fontSize: 14)),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FestivalPreview(style: st, lights: lights, greeting: greeting))),
          icon: const Icon(Icons.phone_android),
          label: const Text('Preview on my phone'),
        ),
        const SizedBox(height: 8),
        ElevatedButton(onPressed: busy ? null : () => _save(true), child: Text(enabled ? 'Save changes' : 'Turn on ${st.name} theme')),
        if (enabled) TextButton(onPressed: busy ? null : () => _save(false), child: const Text('Switch off', style: TextStyle(color: C.red))),
      ]),
    );
  }
}

/// Full-screen look at the passenger Home header with a festival theme.
class FestivalPreview extends StatelessWidget {
  final FestivalStyle style;
  final bool lights;
  final bool greeting;
  const FestivalPreview({super.key, required this.style, this.lights = true, this.greeting = true});
  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    Widget cell(String l, String v, {bool hint = false}) => Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: C.muted)),
            Text(v, style: TextStyle(fontSize: 17, color: hint ? C.faint : C.ink)),
          ]),
        );
    return Scaffold(
      backgroundColor: C.bg,
      body: Stack(children: [
        ListView(padding: EdgeInsets.zero, children: [
          Stack(children: [
            Positioned(left: 0, right: 0, top: 0, height: top + 300, child: FestiveBackground(style: style, animate: lights)),
            Padding(
              padding: EdgeInsets.fromLTRB(20, top + 40, 20, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [const HopLogo(size: 40), const SizedBox(width: 10), Text('Hello, Suraj!', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: style.text))]),
                const SizedBox(height: 18),
                FestiveHeadline(style, greeting: greeting),
                const SizedBox(height: 70),
                Container(
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: style.accent, width: 2)),
                  clipBehavior: Clip.antiAlias,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    cell('From', 'Lucknow'),
                    const Divider(height: 1),
                    cell('To', 'Varanasi'),
                    const Divider(height: 1),
                    cell('Departure', 'Today'),
                    Container(
                      height: 56,
                      color: style.accent,
                      alignment: Alignment.center,
                      child: const Text('Search', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: style.stripBg, borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    Text(style.emoji, style: const TextStyle(fontSize: 22)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(style.strip, style: TextStyle(color: style.stripFg, fontWeight: FontWeight.w700))),
                  ]),
                ),
              ]),
            ),
          ]),
        ]),
        Positioned(
          top: top + 4,
          right: 8,
          child: IconButton.filled(
            style: IconButton.styleFrom(backgroundColor: Colors.black38),
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, color: Colors.white),
          ),
        ),
      ]),
    );
  }
}
