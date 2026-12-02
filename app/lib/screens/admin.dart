import 'package:flutter/material.dart';

import '../api.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';

/// HopHop Admin app (separate APK, admin Google accounts only).
class AdminHome extends StatefulWidget {
  const AdminHome({super.key});
  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    final pages = [_Dashboard(onGo: (i) => setState(() => tab = i)), const _Verify(), const _Reports(), const _Users(), const _SupportThreads()];
    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        indicatorColor: C.yellow,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.verified_user_outlined), label: 'Verify'),
          NavigationDestination(icon: Icon(Icons.flag_outlined), label: 'Reports'),
          NavigationDestination(icon: Icon(Icons.people_outline), label: 'Users'),
          NavigationDestination(icon: Icon(Icons.support_agent), label: 'Support'),
        ],
      ),
    );
  }
}

PreferredSizeWidget _bar(String title, {List<Widget>? actions}) => AppBar(
      backgroundColor: C.ink,
      foregroundColor: Colors.white,
      titleTextStyle: const TextStyle(fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white),
      automaticallyImplyLeading: false,
      title: Row(children: [const HopLogo(size: 32), const SizedBox(width: 10), Text(title)]),
      actions: actions,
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
        load: () async => Map<String, dynamic>.from(await Api.get('/admin/stats')),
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
              const Expanded(child: SizedBox()),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              stat('${s['openReports']}', 'Open reports', c: C.red, onTap: () => widget.onGo(2)),
              const SizedBox(width: 12),
              stat('${s['supportWaiting']}', 'Support waiting', onTap: () => widget.onGo(4)),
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
  const _SupportThreads();
  @override
  State<_SupportThreads> createState() => _SupportThreadsState();
}

class _SupportThreadsState extends State<_SupportThreads> {
  Key k = UniqueKey();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _bar('Support'),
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
