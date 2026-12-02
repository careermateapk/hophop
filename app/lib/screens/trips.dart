import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'ride.dart';
import 'shell.dart';

class TripsTab extends StatefulWidget {
  const TripsTab({super.key});
  @override
  State<TripsTab> createState() => TripsTabState();
}

class TripsTabState extends State<TripsTab> {
  bool past = false;
  Key k = UniqueKey();
  void reload() => setState(() => k = UniqueKey());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('My trips')), automaticallyImplyLeading: false),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: const Color(0xFFEEF2F0), borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              for (final p in [false, true])
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => past = p),
                    child: Container(
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: past == p ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(11)),
                      child: Text(t(p ? 'Past' : 'Upcoming'), style: TextStyle(fontWeight: past == p ? FontWeight.w700 : FontWeight.w400, color: past == p ? C.green : C.muted)),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        Expanded(
          child: Loader<Map<String, dynamic>>(
            key: k,
            load: () async => Map<String, dynamic>.from(await Api.get('/trips')),
            builder: (context, d, reload) {
              final list = List<Map<String, dynamic>>.from((d[past ? 'past' : 'upcoming'] as List).map((e) => Map<String, dynamic>.from(e)));
              if (list.isEmpty) {
                return RefreshIndicator(
                  onRefresh: reload,
                  child: ListView(children: [
                    const SizedBox(height: 60),
                    EmptyView(
                      icon: Icons.confirmation_number_outlined,
                      title: t(past ? 'No past trips yet' : 'No upcoming trips'),
                      body: past ? null : t('Search for a ride or offer your empty seats.'),
                      action: past ? null : SizedBox(width: 200, child: ElevatedButton(onPressed: () => HomeShell.go(0), child: Text(t('Find a ride')))),
                    ),
                  ]),
                );
              }
              return RefreshIndicator(
                onRefresh: reload,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (c, i) => list[i]['role'] == 'driver' ? _DriverTrip(list[i], onChanged: reload) : _PassengerTrip(list[i], onChanged: reload),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

String _route(Map ride) => ride['kind'] == 'commute' ? '${shortPlace(ride['fromName'])} → ${shortPlace(ride['toName'])}' : '${ride['fromCity']} → ${ride['toCity']}';

class _DriverTrip extends StatelessWidget {
  final Map<String, dynamic> e;
  final Future<void> Function() onChanged;
  const _DriverTrip(this.e, {required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final ride = Map<String, dynamic>.from(e['ride']);
    final bookings = List<Map>.from(e['bookings'] ?? []);
    final active = bookings.where((b) => b['status'] == 'confirmed' || b['status'] == 'pending').toList();
    final booked = active.where((b) => b['status'] == 'confirmed').fold<int>(0, (s, b) => s + (b['seats'] as int));
    final requests = active.where((b) => b['status'] == 'pending').length;
    final cancelled = ride['status'] != 'active';
    return CardBox(
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => RideDetailScreen(rideId: ride['id'] as String, date: e['date'] as String)));
        onChanged();
      },
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Pill(t('As driver')),
          if (ride['kind'] == 'commute') ...[const SizedBox(width: 6), Pill(daysLabel(ride['days'] as String?), icon: Icons.repeat_rounded, bg: const Color(0xFFEEF2FF), fg: const Color(0xFF3730A3))],
          if (cancelled) ...[const SizedBox(width: 6), Pill(t('Cancelled'), bg: const Color(0xFFFEE2E2), fg: const Color(0xFF991B1B))],
          const Spacer(),
          Text(niceDate(e['date'] as String), style: const TextStyle(fontSize: 12, color: C.muted)),
        ]),
        const SizedBox(height: 10),
        Text(_route(ride), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        Text('${niceTime(ride['time'] as String?)} · ${rupees(ride['price'] as num)} ${t('per seat')} · $booked/${ride['seats']} ${t('booked')}', style: const TextStyle(fontSize: 13, color: C.muted)),
        if (requests > 0) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: C.amberBg, borderRadius: BorderRadius.circular(12)),
            child: Text('$requests ${t(requests == 1 ? 'new booking request' : 'new booking requests')}', style: const TextStyle(fontWeight: FontWeight.w700, color: C.amber, fontSize: 13)),
          ),
        ],
        if (active.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(children: [
            for (final b in active.take(5)) Padding(padding: const EdgeInsets.only(right: 4), child: Avatar(photo: b['passenger']['photo'] as String?, name: b['passenger']['name'] as String, size: 30)),
          ]),
        ],
      ]),
    );
  }
}

class _PassengerTrip extends StatelessWidget {
  final Map<String, dynamic> e;
  final Future<void> Function() onChanged;
  const _PassengerTrip(this.e, {required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final ride = Map<String, dynamic>.from(e['ride']);
    final b = Map<String, dynamic>.from(e['booking']);
    final d = Map<String, dynamic>.from(e['driver']);
    final status = b['status'] as String;
    final pill = {
      'pending': [t('Waiting'), C.amberBg, C.amber],
      'confirmed': [t('Confirmed'), C.mint, C.green],
      'rejected': [t('Declined'), const Color(0xFFFEE2E2), const Color(0xFF991B1B)],
      'cancelled': [t('Cancelled'), const Color(0xFFFEE2E2), const Color(0xFF991B1B)],
    }[status]!;
    return CardBox(
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => BookingScreen(bookingId: b['id'] as String)));
        onChanged();
      },
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Pill(t('As passenger'), bg: const Color(0xFFEEF2FF), fg: const Color(0xFF3730A3)),
          const SizedBox(width: 6),
          Pill(pill[0] as String, bg: pill[1] as Color, fg: pill[2] as Color),
          const Spacer(),
          Text(niceDate(e['date'] as String), style: const TextStyle(fontSize: 12, color: C.muted)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Avatar(photo: d['photo'] as String?, name: d['name'] as String, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_route(ride), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Text('${niceTime(ride['time'] as String?)} · ${t('with')} ${d['name']} · ${rupees((b['price'] as num) * (b['seats'] as num))}', style: const TextStyle(fontSize: 13, color: C.muted)),
            ]),
          ),
          const Icon(Icons.chevron_right, color: C.muted),
        ]),
      ]),
    );
  }
}
