import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../i18n.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'chats.dart';
import 'profile.dart';
import 'shell.dart';

Future<void> callPhone(BuildContext context, String? phone) async {
  if (phone == null || phone.isEmpty) return toast(context, t('Phone number is shown after the booking is confirmed'));
  await launchUrl(Uri.parse('tel:+91$phone'));
}

/// Ride page. Passengers see details and book; the driver sees passengers and requests.
class RideDetailScreen extends StatefulWidget {
  final String rideId;
  final String? date;
  final int seats;
  const RideDetailScreen({super.key, required this.rideId, this.date, this.seats = 1});
  @override
  State<RideDetailScreen> createState() => _RideDetailScreenState();
}

class _RideDetailScreenState extends State<RideDetailScreen> {
  Key k = UniqueKey();
  late String? date = widget.date;
  bool busy = false;

  Future<Map<String, dynamic>> _load() async => Map<String, dynamic>.from(await Api.get('/rides/${widget.rideId}${date != null ? '?date=$date' : ''}'));

  void _reload() => setState(() => k = UniqueKey());

  Future<void> _book(Map ride) async {
    if (!Session.i.profileComplete) return toast(context, t('Please complete your profile first'), error: true);
    setState(() => busy = true);
    try {
      final r = await Api.post('/rides/${widget.rideId}/book', {'date': ride['date'], 'seats': widget.seats});
      if (!mounted) return;
      await Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => BookedScreen(booking: Map<String, dynamic>.from(r['booking']), ride: Map<String, dynamic>.from(ride))));
    } catch (e) {
      if (mounted) toast(context, e, error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Loader<Map<String, dynamic>>(
      key: k,
      load: _load,
      builder: (context, d, reload) {
        final ride = Map<String, dynamic>.from(d['ride']);
        final driver = Map<String, dynamic>.from(d['driver']);
        final car = d['car'] == null ? null : Map<String, dynamic>.from(d['car']);
        final isDriver = d['isDriver'] == true;
        final my = d['myBooking'] == null ? null : Map<String, dynamic>.from(d['myBooking']);
        final passengers = List<Map<String, dynamic>>.from((d['passengers'] as List).map((e) => Map<String, dynamic>.from(e)));
        final commute = ride['kind'] == 'commute';
        final departed = ride['departed'] == true;
        final cancelled = ride['status'] != 'active';
        final stops = List.from(ride['stops'] ?? []);
        final prefs = Map<String, dynamic>.from(ride['prefs'] ?? {});
        return Scaffold(
          appBar: AppBar(
            title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('Ride details')),
              Text('${niceDate(ride['date'] as String?)}${commute ? ' · ${daysLabel(ride['days'] as String?)}' : ''}', style: const TextStyle(fontSize: 12, color: C.muted, fontWeight: FontWeight.w400)),
            ]),
            actions: [
              IconButton(
                tooltip: t('Share'),
                icon: const Icon(Icons.share_outlined),
                onPressed: () => Share.share('${t('Ride on HopHop')}: ${ride['fromCity']} → ${ride['toCity']}, ${niceDate(ride['date'] as String?)} ${niceTime(ride['time'] as String?)}, ${rupees(ride['price'] as num)} ${t('per seat')}.'),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
              if (cancelled) ...[InfoBox(t('This ride was cancelled.'), icon: Icons.cancel_outlined, bg: const Color(0xFFFEE2E2), fg: const Color(0xFF991B1B)), const SizedBox(height: 12)],
              if (commute && isDriver) ...[
                SizedBox(
                  height: 44,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final nd in List<String>.from(ride['nextDates'] ?? []).take(10)) ...[
                      SelectChip(niceDate(nd), on: nd == ride['date'], onTap: () => setState(() {
                            date = nd;
                            k = UniqueKey();
                          })),
                      const SizedBox(width: 8),
                    ],
                  ]),
                ),
                const SizedBox(height: 10),
              ],
              CardBox(
                child: Column(children: [
                  _Stop(time: niceTime(ride['time'] as String?), place: shortPlace(ride['fromName']), sub: ride['fromName'] as String),
                  for (final s in stops) _Stop(time: s['time'] != null ? niceTime(s['time'] as String) : '', place: shortPlace(s['name']), sub: t('Stop on the way')),
                  _Stop(time: '', place: shortPlace(ride['toName']), sub: ride['toName'] as String, last: true),
                ]),
              ),
              const SizedBox(height: 12),
              CardBox(
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t('Price per seat'), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(t('Pay driver in cash or UPI'), style: const TextStyle(fontSize: 12, color: C.muted)),
                    ]),
                  ),
                  Text(rupees(ride['price'] as num), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                ]),
              ),
              const SizedBox(height: 12),
              if (!isDriver)
                CardBox(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => UserProfileScreen(userId: driver['id'] as String))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Avatar(photo: driver['photo'] as String?, name: driver['name'] as String, size: 52, verified: driver['verified']?['driver'] == true),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Flexible(child: Text(driver['name'] as String, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                            if (driver['verified']?['driver'] == true) ...[const SizedBox(width: 4), const VerifiedBadge(size: 17)],
                          ]),
                          Stars(rating: driver['rating'] as num?, count: (driver['ratingCount'] ?? 0) as int),
                          const SizedBox(height: 3),
                          RelBadge(driver['reliability'] as String?),
                        ]),
                      ),
                      const Icon(Icons.chevron_right, color: C.muted),
                    ]),
                    const SizedBox(height: 10),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      if (driver['verified']?['driver'] == true) Pill(t('Verified driver'), icon: Icons.verified_rounded),
                      if (ride['instant'] == true) Pill(t('Instant booking'), icon: Icons.bolt_rounded),
                      if (ride['ladiesOnly'] == true) Pill(t('Ladies only'), icon: Icons.female_rounded, bg: const Color(0xFFFEF3C7), fg: C.amber),
                    ]),
                    if (car != null) ...[
                      const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider()),
                      Row(children: [
                        const Icon(Icons.directions_car_outlined, color: C.muted, size: 20),
                        const SizedBox(width: 8),
                        Expanded(child: Text('${car['model']} · ${car['color']}${car['number'] != null ? ' · ${car['number']}' : ''}', style: const TextStyle(fontSize: 14))),
                      ]),
                    ],
                    const SizedBox(height: 10),
                    _Prefs(prefs),
                    if ((ride['notes'] as String? ?? '').isNotEmpty) ...[const SizedBox(height: 10), Text('“${ride['notes']}”', style: const TextStyle(color: C.muted, fontStyle: FontStyle.italic))],
                  ]),
                ),
              if (isDriver) ...[
                SectionTitle('${t('Passengers')} · ${ride['seats'] - ride['seatsLeft']}/${ride['seats']} ${t('seats booked')}'),
                if (passengers.isEmpty) CardBox(child: Text(t('No bookings yet for this day.'), style: const TextStyle(color: C.muted))),
                for (final p in passengers) ...[
                  _PassengerRow(p: p, onChanged: _reload),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 8),
                _Prefs(prefs),
              ] else if (passengers.isNotEmpty) ...[
                const SizedBox(height: 12),
                CardBox(
                  child: Row(children: [
                    for (final p in passengers.take(3)) Padding(padding: const EdgeInsets.only(right: 4), child: Avatar(photo: p['photo'] as String?, name: p['name'] as String, size: 32)),
                    const SizedBox(width: 6),
                    Expanded(child: Text('${passengers.map((p) => p['name']).join(', ')} ${t('also going')}', style: const TextStyle(fontSize: 13))),
                  ]),
                ),
              ],
            ]),
          ),
          bottomNavigationBar: _bottom(context, ride, driver, my, isDriver, departed, cancelled),
        );
      },
    );
  }

  Widget? _bottom(BuildContext context, Map<String, dynamic> ride, Map driver, Map? my, bool isDriver, bool departed, bool cancelled) {
    Widget bar(Widget child) => Container(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: C.line))),
          child: child,
        );
    if (isDriver) {
      if (cancelled || departed) return null;
      return bar(Row(children: [
        Expanded(
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: C.red, side: const BorderSide(color: Color(0xFFFCA5A5), width: 1.5)),
            onPressed: () async {
              final ok = await confirm(context, 'Cancel this ride?', ride['kind'] == 'commute' ? 'All upcoming days of this commute ride will be cancelled and passengers will be told.' : 'Passengers will be told that the ride is cancelled.', ok: 'Cancel ride', danger: true);
              if (!ok || !context.mounted) return;
              if (await act(context, () => Api.delete('/rides/${widget.rideId}')) && context.mounted) {
                toast(context, t('Ride cancelled'));
                _reload();
              }
            },
            child: Text(t('Cancel ride')),
          ),
        ),
      ]));
    }
    if (my != null && (my['status'] == 'confirmed' || my['status'] == 'pending')) {
      return bar(ElevatedButton(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BookingScreen(bookingId: my['id'] as String))),
        child: Text(t(my['status'] == 'pending' ? 'Request sent · View booking' : 'You are booked · View booking')),
      ));
    }
    if (cancelled || departed) return null;
    if ((ride['seatsLeft'] as int) < widget.seats) return bar(Text(t('This ride is full'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)));
    return bar(Row(children: [
      Expanded(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${widget.seats} ${t(widget.seats == 1 ? 'seat' : 'seats')}', style: const TextStyle(fontSize: 12, color: C.muted)),
          Text(rupees((ride['price'] as num) * widget.seats), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        ]),
      ),
      SizedBox(
        width: 200,
        child: ElevatedButton.icon(
          onPressed: busy ? null : () => _book(ride),
          icon: Icon(ride['instant'] == true ? Icons.bolt_rounded : Icons.send_rounded, size: 18),
          label: Text(t(ride['instant'] == true ? 'Book seat' : 'Request seat')),
        ),
      ),
    ]));
  }
}

class _Stop extends StatelessWidget {
  final String time;
  final String place;
  final String sub;
  final bool last;
  const _Stop({required this.time, required this.place, required this.sub, this.last = false});
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(width: 64, child: Text(time, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Column(children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(shape: BoxShape.circle, color: last ? C.brand : Colors.white, border: Border.all(color: C.brand, width: 2.5)),
              ),
              if (!last) Expanded(child: Container(width: 2.5, color: const Color(0xFFCDE9DC))),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(place, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.muted)),
              ]),
            ),
          ),
        ]),
      );
}

class _Prefs extends StatelessWidget {
  final Map prefs;
  const _Prefs(this.prefs);
  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        _chip(prefs['noSmoking'] == true ? Icons.smoke_free : Icons.smoking_rooms_outlined, t(prefs['noSmoking'] == true ? 'No smoking' : 'Smoking OK')),
        if (prefs['ac'] == true) _chip(Icons.ac_unit, t('AC')),
        _chip(Icons.pets_outlined, t(prefs['pets'] == true ? 'Pets OK' : 'No pets')),
      ]);
  Widget _chip(IconData i, String s) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(border: Border.all(color: C.field), borderRadius: BorderRadius.circular(16)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 15, color: C.muted), const SizedBox(width: 5), Text(s, style: const TextStyle(fontSize: 12.5))]),
      );
}

class _PassengerRow extends StatelessWidget {
  final Map<String, dynamic> p;
  final VoidCallback onChanged;
  const _PassengerRow({required this.p, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final pending = p['status'] == 'pending';
    return CardBox(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => UserProfileScreen(userId: p['id'] as String))),
          child: Avatar(photo: p['photo'] as String?, name: p['name'] as String, size: 42),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
            Row(children: [
              Stars(rating: p['rating'] as num?, size: 12),
              Text(' · ${p['seats']} ${t(p['seats'] == 1 ? 'seat' : 'seats')}', style: const TextStyle(fontSize: 12, color: C.muted)),
              if (pending) ...[const SizedBox(width: 6), Pill(t('Request'), bg: C.amberBg, fg: C.amber)],
            ]),
          ]),
        ),
        if (pending) ...[
          IconButton.outlined(
            tooltip: t('Decline'),
            icon: const Icon(Icons.close, color: C.red),
            onPressed: () async {
              if (await act(context, () => Api.post('/bookings/${p['bookingId']}/reject'))) onChanged();
            },
          ),
          const SizedBox(width: 6),
          IconButton.filled(
            tooltip: t('Accept'),
            style: IconButton.styleFrom(backgroundColor: C.green),
            icon: const Icon(Icons.check, color: Colors.white),
            onPressed: () async {
              if (await act(context, () => Api.post('/bookings/${p['bookingId']}/accept'))) onChanged();
            },
          ),
        ] else ...[
          IconButton(tooltip: t('Call'), icon: const Icon(Icons.call_outlined, color: C.green), onPressed: () => callPhone(context, p['phone'] as String?)),
          IconButton(
            tooltip: t('Chat'),
            icon: const Icon(Icons.chat_bubble_outline, color: C.green),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(bookingId: p['bookingId'] as String, name: p['name'] as String, photo: p['photo'] as String?))),
          ),
        ],
      ]),
    );
  }
}

class BookedScreen extends StatelessWidget {
  final Map<String, dynamic> booking;
  final Map<String, dynamic> ride;
  const BookedScreen({super.key, required this.booking, required this.ride});
  @override
  Widget build(BuildContext context) {
    final pending = booking['status'] == 'pending';
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(24, 24, 24, 24), children: [
          Align(alignment: Alignment.centerRight, child: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))),
          Center(
            child: Container(
              width: 110,
              height: 110,
              decoration: const BoxDecoration(color: C.mint, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(color: pending ? const Color(0xFFF59E0B) : C.brand, shape: BoxShape.circle),
                child: Icon(pending ? Icons.hourglass_top_rounded : Icons.check_rounded, color: Colors.white, size: 42),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(t(pending ? 'Request sent!' : 'Seat booked!'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(t(pending ? 'The driver will accept or decline soon. We will tell you.' : 'The driver has been told. Have a safe trip.'), textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
          const SizedBox(height: 20),
          CardBox(
            color: const Color(0xFFF8FAF9),
            child: Column(children: [
              _kv(t('Route'), '${ride['fromCity']} → ${ride['toCity']}'),
              _kv(t('Date & time'), '${niceDate(booking['date'] as String)}, ${niceTime(ride['time'] as String?)}'),
              _kv(t('Pickup'), shortPlace(ride['fromName'])),
              _kv(t('Seats'), '${booking['seats']}'),
              const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider()),
              Row(children: [
                Expanded(child: Text(t('Pay to driver'), style: const TextStyle(fontWeight: FontWeight.w700))),
                Text(rupees((booking['price'] as num) * (booking['seats'] as num)), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          InfoBox(t('Pay the driver in cash or UPI when you meet at pickup.'), icon: Icons.account_balance_wallet_outlined, bg: C.amberBg, fg: C.amber),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => BookingScreen(bookingId: booking['id'] as String))),
            icon: const Icon(Icons.chat_bubble_outline),
            label: Text(t('Chat with driver')),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () {
              Navigator.of(context).popUntil((r) => r.isFirst);
              HomeShell.go(1);
            },
            child: Text(t('View my trips')),
          ),
        ]),
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(k, style: const TextStyle(color: C.muted, fontSize: 14))),
          Flexible(child: Text(v, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
        ]),
      );
}

/// One booking, for the passenger or the driver: chat, call, cancel, live trip, rating, report.
class BookingScreen extends StatefulWidget {
  final String bookingId;
  const BookingScreen({super.key, required this.bookingId});
  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  Key k = UniqueKey();
  @override
  Widget build(BuildContext context) {
    return Loader<Map<String, dynamic>>(
      key: k,
      load: () async => Map<String, dynamic>.from(await Api.get('/bookings/${widget.bookingId}')),
      builder: (context, d, reload) {
        final b = Map<String, dynamic>.from(d['booking']);
        final ride = Map<String, dynamic>.from(d['ride']);
        final other = Map<String, dynamic>.from(d['other']);
        final passenger = d['role'] == 'passenger';
        final status = b['status'] as String;
        final open = status == 'pending' || status == 'confirmed';
        final departed = ride['departed'] == true;
        final statusText = {
          'pending': t('Waiting for driver'),
          'confirmed': t('Confirmed'),
          'rejected': t('Declined'),
          'cancelled': t('Cancelled'),
        }[status];
        return Scaffold(
          appBar: AppBar(title: Text(t('Booking'))),
          body: RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              CardBox(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Pill(statusText ?? status,
                        bg: status == 'confirmed' ? C.mint : status == 'pending' ? C.amberBg : const Color(0xFFFEE2E2),
                        fg: status == 'confirmed' ? C.green : status == 'pending' ? C.amber : const Color(0xFF991B1B)),
                    const Spacer(),
                    Text(niceDate(b['date'] as String), style: const TextStyle(fontSize: 13, color: C.muted)),
                  ]),
                  const SizedBox(height: 12),
                  RouteLine(fromTime: (ride['time'] ?? '') as String, from: shortPlace(ride['fromName']), to: shortPlace(ride['toName'])),
                  const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider()),
                  Row(children: [
                    Text('${b['seats']} ${t(b['seats'] == 1 ? 'seat' : 'seats')}', style: const TextStyle(color: C.muted)),
                    const Spacer(),
                    Text(rupees((b['price'] as num) * (b['seats'] as num)), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  ]),
                ]),
              ),
              const SizedBox(height: 12),
              CardBox(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => UserProfileScreen(userId: other['id'] as String))),
                child: Row(children: [
                  Avatar(photo: other['photo'] as String?, name: other['name'] as String, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(other['name'] as String, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      Text(t(passenger ? 'Driver' : 'Passenger'), style: const TextStyle(fontSize: 12, color: C.muted)),
                    ]),
                  ),
                  if (status == 'confirmed') IconButton.outlined(tooltip: t('Call'), icon: const Icon(Icons.call_outlined, color: C.green), onPressed: () => callPhone(context, other['phone'] as String?)),
                ]),
              ),
              const SizedBox(height: 12),
              if (open)
                ElevatedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(bookingId: b['id'] as String, name: other['name'] as String, photo: other['photo'] as String?))),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: Text(t('Chat')),
                ),
              if (status == 'confirmed' && !departed && b['date'] == todayYmd()) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LiveTripScreen(ride: ride, other: other))),
                  icon: const Icon(Icons.shield_outlined),
                  label: Text(t('Start trip · Share live & SOS')),
                ),
              ],
              if (status == 'confirmed' && departed) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LiveTripScreen(ride: ride, other: other))),
                  icon: const Icon(Icons.shield_outlined),
                  label: Text(t('Trip safety · Share live & SOS')),
                ),
              ],
              if (d['canRate'] == true) ...[
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: () async {
                    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => RateScreen(bookingId: b['id'] as String, other: other)));
                    if (ok == true) setState(() => k = UniqueKey());
                  },
                  icon: const Icon(Icons.star_rounded),
                  label: Text('${t('Rate')} ${other['name']}'),
                ),
              ],
              if (d['rated'] == true) ...[const SizedBox(height: 10), InfoBox(t('Thanks! You rated this ride.'), icon: Icons.star_rounded, bg: C.mint, fg: C.green)],
              if (open && !departed) ...[
                const SizedBox(height: 10),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: C.red, side: const BorderSide(color: Color(0xFFFCA5A5), width: 1.5)),
                  onPressed: () async {
                    if (!await confirm(context, 'Cancel booking?', 'The other person will be told.', ok: 'Cancel booking', danger: true)) return;
                    if (!context.mounted) return;
                    if (await act(context, () => Api.post('/bookings/${b['id']}/cancel'))) setState(() => k = UniqueKey());
                  },
                  child: Text(t('Cancel booking')),
                ),
              ],
              const SizedBox(height: 18),
              Center(
                child: TextButton.icon(
                  onPressed: () => reportUser(context, other['id'] as String, bookingId: b['id'] as String),
                  icon: const Icon(Icons.flag_outlined, color: C.red, size: 18),
                  label: Text(t('Report a problem'), style: const TextStyle(color: C.red)),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }
}

/// Trip safety: share a live Google Maps link, call 112 (SOS).
class LiveTripScreen extends StatefulWidget {
  final Map<String, dynamic> ride;
  final Map<String, dynamic> other;
  const LiveTripScreen({super.key, required this.ride, required this.other});
  @override
  State<LiveTripScreen> createState() => _LiveTripScreenState();
}

class _LiveTripScreenState extends State<LiveTripScreen> {
  bool locating = false;
  double hold = 0;
  bool holding = false;

  Future<String?> _locationLink() async {
    setState(() => locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) toast(context, t('Please turn on location (GPS)'), error: true);
        return null;
      }
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
        if (mounted) toast(context, t('Location permission is needed to share your trip'), error: true);
        return null;
      }
      final pos = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)));
      return 'https://maps.google.com/?q=${pos.latitude.toStringAsFixed(6)},${pos.longitude.toStringAsFixed(6)}';
    } catch (_) {
      if (mounted) toast(context, t('Could not get your location. Try again outside or near a window.'), error: true);
      return null;
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  String _message(String link) {
    final r = widget.ride;
    final car = widget.other;
    return '${t('I am travelling with HopHop')}: ${r['fromCity']} → ${r['toCity']}, ${niceTime(r['time'] as String?)}. '
        '${t('With')}: ${car['name']}${car['phone'] != null ? ' (+91 ${car['phone']})' : ''}. ${t('My location')}: $link';
  }

  Future<void> _share({String? phone}) async {
    final link = await _locationLink();
    if (link == null) return;
    final msg = _message(link);
    if (phone != null) {
      final ok = await launchUrl(Uri.parse('https://wa.me/91$phone?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication);
      if (!ok) await launchUrl(Uri.parse('sms:+91$phone?body=${Uri.encodeComponent(msg)}'));
    } else {
      await Share.share(msg);
    }
  }

  Future<void> _sos() async {
    setState(() {
      holding = false;
      hold = 0;
    });
    await launchUrl(Uri.parse('tel:112'));
    final contacts = List.from(Session.i.me?['emergency'] ?? []);
    if (contacts.isNotEmpty) {
      final link = await _locationLink();
      if (link == null) return;
      final nums = contacts.map((c) => '+91${c['phone']}').join(';');
      await launchUrl(Uri.parse('sms:$nums?body=${Uri.encodeComponent('SOS! ${t('I need help.')} ${_message(link)}')}'));
    }
  }

  Future<void> _startHold() async {
    setState(() => holding = true);
    for (var i = 1; i <= 30; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
      if (!holding || !mounted) return;
      setState(() => hold = i / 30);
    }
    if (holding && mounted) _sos();
  }

  @override
  Widget build(BuildContext context) {
    final contacts = List<Map>.from(Session.i.me?['emergency'] ?? []);
    final r = widget.ride;
    return Scaffold(
      appBar: AppBar(title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t('Trip safety')), Text('${r['fromCity']} → ${r['toCity']}', style: const TextStyle(fontSize: 12, color: C.muted, fontWeight: FontWeight.w400))])),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        CardBox(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.share_location_rounded, color: C.green),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t('Share live trip'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(t('Family can see where you are on Google Maps'), style: const TextStyle(fontSize: 12, color: C.muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            for (final c in contacts)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Avatar(name: c['name'] as String, size: 36),
                title: Text(c['name'] as String),
                subtitle: Text('+91 ${c['phone']}'),
                trailing: TextButton(onPressed: locating ? null : () => _share(phone: c['phone'] as String), child: Text(t('Send'))),
              ),
            if (contacts.isEmpty)
              TextButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EmergencyContactsScreen())).then((_) => setState(() {})),
                icon: const Icon(Icons.add),
                label: Text(t('Add emergency contacts')),
              ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: locating ? null : () => _share(),
              icon: locating ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.share_outlined),
              label: Text(t('Share location link')),
            ),
          ]),
        ),
        const SizedBox(height: 40),
        Center(
          child: GestureDetector(
            onLongPressStart: (_) => _startHold(),
            onLongPressEnd: (_) => setState(() {
              holding = false;
              hold = 0;
            }),
            child: Semantics(
              button: true,
              label: 'SOS',
              child: SizedBox(
                width: 150,
                height: 150,
                child: Stack(alignment: Alignment.center, children: [
                  Container(decoration: const BoxDecoration(color: Color(0xFFFEE2E2), shape: BoxShape.circle)),
                  SizedBox(width: 140, height: 140, child: CircularProgressIndicator(value: hold, strokeWidth: 6, color: C.red, backgroundColor: Colors.transparent)),
                  Container(
                    width: 108,
                    height: 108,
                    decoration: const BoxDecoration(color: C.red, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: const Text('SOS', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(t('Hold for 3 seconds to call 112 and send your location to your emergency contacts'), textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 13)),
      ]),
    );
  }
}

class RateScreen extends StatefulWidget {
  final String bookingId;
  final Map<String, dynamic> other;
  const RateScreen({super.key, required this.bookingId, required this.other});
  @override
  State<RateScreen> createState() => _RateScreenState();
}

class _RateScreenState extends State<RateScreen> {
  int stars = 0;
  final tags = <String>{};
  final comment = TextEditingController();
  bool busy = false;
  static const allTags = ['On time', 'Safe driving', 'Friendly', 'Clean car', 'Good music', 'Polite'];

  @override
  Widget build(BuildContext context) {
    const labels = ['', 'Bad', 'Not good', 'OK', 'Great!', 'Excellent!'];
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(t('Rate your ride'))),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        Center(child: Avatar(photo: widget.other['photo'] as String?, name: widget.other['name'] as String, size: 84)),
        const SizedBox(height: 12),
        Text('${t('How was your ride with')} ${widget.other['name']}?', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 1; i <= 5; i++)
            IconButton(
              iconSize: 42,
              tooltip: '$i',
              onPressed: () => setState(() => stars = i),
              icon: Icon(i <= stars ? Icons.star_rounded : Icons.star_outline_rounded, color: i <= stars ? const Color(0xFFF59E0B) : C.faint),
            ),
        ]),
        Text(t(labels[stars]), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          for (final tag in allTags)
            SelectChip(t(tag), on: tags.contains(tag), onTap: () => setState(() => tags.contains(tag) ? tags.remove(tag) : tags.add(tag))),
        ]),
        const SizedBox(height: 16),
        TextField(controller: comment, maxLines: 4, maxLength: 400, decoration: InputDecoration(hintText: t('Write a short review (optional)'))),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: stars == 0 || busy
              ? null
              : () async {
                  setState(() => busy = true);
                  final ok = await act(context, () => Api.post('/bookings/${widget.bookingId}/rate', {'stars': stars, 'tags': tags.toList(), 'comment': comment.text.trim()}));
                  if (mounted) setState(() => busy = false);
                  if (ok && context.mounted) {
                    toast(context, t('Thanks for rating!'));
                    Navigator.pop(context, true);
                  }
                },
          child: Text(t('Submit rating')),
        ),
      ]),
    );
  }
}

Future<void> reportUser(BuildContext context, String userId, {String? bookingId}) async {
  const reasons = ['Did not show up', 'Rude or abusive', 'Unsafe driving', 'Asked for more money', 'Fake profile', 'Harassment', 'Other'];
  final reason = await showModalBottomSheet<String>(
    context: context,
    builder: (c) => SafeArea(
      child: ListView(shrinkWrap: true, children: [
        Padding(padding: const EdgeInsets.all(16), child: Text(t('What went wrong?'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
        for (final r in reasons) ListTile(title: Text(t(r)), onTap: () => Navigator.pop(c, r)),
      ]),
    ),
  );
  if (reason == null || !context.mounted) return;
  final details = await askText(context, 'Tell us more (optional)', hint: 'What happened?', maxLines: 4);
  if (!context.mounted) return;
  if (await act(context, () => Api.post('/reports', {'againstId': userId, 'bookingId': bookingId, 'reason': reason, 'details': details ?? ''}))) {
    if (context.mounted) toast(context, t('Thanks. The HopHop team will check this.'));
  }
}
