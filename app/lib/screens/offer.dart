import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../i18n.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'auth.dart';
import 'search.dart';
import 'shell.dart';

/// "Offer ride" button: verified drivers offer a ride, others start verification.
class OfferEntry extends StatelessWidget {
  const OfferEntry({super.key});
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Session.i,
      builder: (context, _) {
        switch (Session.i.driverStatus) {
          case 'approved':
            return const OfferRideScreen();
          case 'pending':
            return const _DriverPending();
          default:
            return const _DriverIntro();
        }
      },
    );
  }
}

class _DriverIntro extends StatelessWidget {
  const _DriverIntro();
  @override
  Widget build(BuildContext context) {
    final rejected = Session.i.driverStatus == 'rejected';
    final note = Session.i.me?['driverNote'] as String?;
    Widget step(IconData i, String title, String body) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 42, height: 42, decoration: const BoxDecoration(color: C.mint, shape: BoxShape.circle), child: Icon(i, color: C.green, size: 22)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t(title), style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(t(body), style: const TextStyle(fontSize: 13, color: C.muted)),
              ]),
            ),
          ]),
        );
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(t('Offer a ride'))),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (rejected) ...[
          InfoBox('${t('Your last request was not approved.')}${note != null ? '\n${t('Reason')}: $note' : ''}', icon: Icons.error_outline, bg: const Color(0xFFFEE2E2), fg: const Color(0xFF991B1B)),
          const SizedBox(height: 16),
        ],
        const Center(child: HopLogo(size: 84)),
        const SizedBox(height: 16),
        Text(t('Become a HopHop driver'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(t('Verify once, then offer rides anytime and share your fuel cost.'), textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
        const SizedBox(height: 24),
        step(Icons.badge_outlined, 'Your identity', 'Masked Aadhaar and PAN card'),
        step(Icons.credit_card_outlined, 'Driving licence', 'Front and back photo'),
        step(Icons.directions_car_outlined, 'Your car', 'Model, colour and number'),
        step(Icons.verified_outlined, 'Quick check', 'Our team checks within 24 hours'),
        const SizedBox(height: 12),
        ElevatedButton(onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const DriverVerifyScreen())), child: Text(t('Start verification'))),
      ]),
    );
  }
}

class _DriverPending extends StatelessWidget {
  const _DriverPending();
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(t('Offer a ride'))),
        body: EmptyView(
          icon: Icons.hourglass_top_rounded,
          title: t('Documents under review'),
          body: t('Our team is checking your documents. This usually takes less than 24 hours. We will tell you in the app.'),
          action: SizedBox(width: 200, child: OutlinedButton(onPressed: () => Session.i.refresh().catchError((_) {}), child: Text(t('Check again')))),
        ),
      );
}

// ---------------- driver verification ----------------
class DriverVerifyScreen extends StatefulWidget {
  const DriverVerifyScreen({super.key});
  @override
  State<DriverVerifyScreen> createState() => _DriverVerifyScreenState();
}

class _DriverVerifyScreenState extends State<DriverVerifyScreen> {
  int step = 0;
  bool loading = true;
  bool busy = false;
  final have = <String>{};
  final uploading = <String>{};
  final last4 = TextEditingController();
  final pan = TextEditingController();
  final dl = TextEditingController();
  final model = TextEditingController();
  final color = TextEditingController();
  final plate = TextEditingController();
  bool consent = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.get('/driver');
      have.addAll(List<String>.from(r['files'] ?? []));
      final d = r['docs'];
      if (d != null) {
        last4.text = d['aadhaarLast4'] ?? '';
        pan.text = d['pan'] ?? '';
        dl.text = d['dlNumber'] ?? '';
        model.text = d['carModel'] ?? '';
        color.text = d['carColor'] ?? '';
        plate.text = d['carNumber'] ?? '';
      }
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  Future<void> _upload(String kind) async {
    final b64 = await pickPhotoBase64(context);
    if (b64 == null) return;
    setState(() => uploading.add(kind));
    final ok = await act(context, () => Api.put('/driver/files/$kind', {'base64': b64}));
    if (mounted) {
      setState(() {
        uploading.remove(kind);
        if (ok) have.add(kind);
      });
    }
  }

  Widget _box(String kind, String label) {
    final done = have.contains(kind);
    final up = uploading.contains(kind);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: up ? null : () => _upload(kind),
        child: Container(
          height: 92,
          decoration: BoxDecoration(
            color: done ? C.mint : const Color(0xFFF3FBF7),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: done ? C.brand : const Color(0xFFA7D8C2), width: 2),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (up)
              const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
            else
              Icon(done ? Icons.check_circle_rounded : Icons.upload_rounded, color: C.green),
            const SizedBox(height: 6),
            Text(done ? t('Uploaded · change') : t(label), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.green)),
          ]),
        ),
      ),
    );
  }

  bool _step1Ok() {
    for (final k in ['aadhaar_front', 'aadhaar_back', 'pan']) {
      if (!have.contains(k)) {
        toast(context, t('Please upload all document photos'), error: true);
        return false;
      }
    }
    if (!RegExp(r'^\d{4}$').hasMatch(last4.text.trim())) {
      toast(context, t('Enter the last 4 digits of Aadhaar'), error: true);
      return false;
    }
    if (!RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$').hasMatch(pan.text.trim().toUpperCase())) {
      toast(context, t('PAN number is not valid (example ABCDE1234F)'), error: true);
      return false;
    }
    if (!consent) {
      toast(context, t('Please agree to document verification'), error: true);
      return false;
    }
    return true;
  }

  Future<void> _submit() async {
    for (final k in ['dl_front', 'dl_back']) {
      if (!have.contains(k)) return toast(context, t('Please upload all document photos'), error: true);
    }
    if (Session.i.me?['photo'] == null) {
      toast(context, t('Please add a clear profile photo first'), error: true);
      await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileSetupScreen(edit: true)));
      return;
    }
    setState(() => busy = true);
    final ok = await act(context, () async {
      await Api.post('/driver/submit', {
        'aadhaarLast4': last4.text.trim(),
        'pan': pan.text.trim(),
        'dlNumber': dl.text.trim(),
        'carModel': model.text.trim(),
        'carColor': color.text.trim(),
        'carNumber': plate.text.trim(),
        'consent': consent,
      });
      await Session.i.refresh();
    });
    if (mounted) setState(() => busy = false);
    if (ok && mounted) {
      toast(context, t('Sent for review. We will tell you soon.'));
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final upper = [UpperCaseTextFormatter()];
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: step == 1 ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => step = 0)) : null,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('Become a driver')),
          Text(step == 0 ? t('Step 1 of 2 · Your identity') : t('Step 2 of 2 · Licence & vehicle'), style: const TextStyle(fontSize: 12, color: C.muted, fontWeight: FontWeight.w400)),
        ]),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(value: step == 0 ? 0.5 : 1, minHeight: 4, color: C.brand, backgroundColor: const Color(0xFFEEF2F0)),
        ),
      ),
      body: loading
          ? const LoadingView()
          : ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 32), children: step == 0
              ? [
                  FieldLabel(t('Masked Aadhaar')),
                  Row(children: [_box('aadhaar_front', 'Front side'), const SizedBox(width: 12), _box('aadhaar_back', 'Back side')]),
                  const SizedBox(height: 10),
                  InfoBox(t('Upload masked Aadhaar (only last 4 digits visible). Download it free from the mAadhaar app or UIDAI website.'), icon: Icons.shield_outlined),
                  const SizedBox(height: 12),
                  FieldLabel(t('Last 4 digits of Aadhaar')),
                  TextField(controller: last4, keyboardType: TextInputType.number, maxLength: 4, inputFormatters: [FilteringTextInputFormatter.digitsOnly], decoration: const InputDecoration(counterText: '', hintText: '4821')),
                  const SizedBox(height: 14),
                  FieldLabel(t('PAN card')),
                  Row(children: [
                    _box('pan', 'PAN photo'),
                    const SizedBox(width: 12),
                    Expanded(child: TextField(controller: pan, maxLength: 10, inputFormatters: upper, decoration: const InputDecoration(counterText: '', hintText: 'ABCDE1234F'))),
                  ]),
                  const SizedBox(height: 14),
                  CheckboxListTile(
                    value: consent,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: C.green,
                    onChanged: (v) => setState(() => consent = v == true),
                    title: Text(t('I agree HopHop can check these documents to verify me'), style: const TextStyle(fontSize: 13)),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(onPressed: () {
                    if (_step1Ok()) setState(() => step = 1);
                  }, child: Text(t('Next'))),
                ]
              : [
                  FieldLabel(t('Driving licence')),
                  Row(children: [_box('dl_front', 'Front side'), const SizedBox(width: 12), _box('dl_back', 'Back side')]),
                  const SizedBox(height: 12),
                  FieldLabel(t('DL number')),
                  TextField(controller: dl, inputFormatters: upper, decoration: const InputDecoration(hintText: 'UP32 2015 0012345')),
                  const SizedBox(height: 14),
                  FieldLabel(t('Vehicle RC (optional)')),
                  Row(children: [_box('rc', 'RC photo')]),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        FieldLabel(t('Car model')),
                        TextField(controller: model, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(hintText: 'Swift Dzire')),
                      ]),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 120,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        FieldLabel(t('Colour')),
                        TextField(controller: color, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(hintText: 'White')),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  FieldLabel(t('Vehicle number')),
                  TextField(controller: plate, inputFormatters: upper, decoration: const InputDecoration(hintText: 'UP32 AB 4242')),
                  const SizedBox(height: 10),
                  Row(children: [
                    const Icon(Icons.verified_user_outlined, color: C.brand, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(t('Our team reviews documents within 24 hours'), style: const TextStyle(fontSize: 12, color: C.muted))),
                  ]),
                  const SizedBox(height: 20),
                  ElevatedButton(onPressed: busy ? null : _submit, child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)) : Text(t('Submit for review'))),
                ]),
    );
  }
}

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) => newValue.copyWith(text: newValue.text.toUpperCase());
}

// ---------------- offer a ride ----------------
class OfferRideScreen extends StatefulWidget {
  const OfferRideScreen({super.key});
  @override
  State<OfferRideScreen> createState() => _OfferRideScreenState();
}

class _OfferRideScreenState extends State<OfferRideScreen> {
  int step = 0;
  String kind = 'city';
  Place? from;
  Place? to;
  final stops = <Place>[];
  String date = ymd(parseYmd(todayYmd()).add(const Duration(days: 1)));
  String startDate = todayYmd();
  String days = '1111100';
  TimeOfDay time = const TimeOfDay(hour: 9, minute: 0);
  bool withReturn = false;
  TimeOfDay returnTime = const TimeOfDay(hour: 18, minute: 30);
  int seats = 3;
  final price = TextEditingController();
  final notes = TextEditingController();
  bool instant = true;
  bool ladies = false;
  bool noSmoking = true;
  bool ac = true;
  bool pets = false;
  bool busy = false;

  String _hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<Place?> _place(String title) => Navigator.push<Place>(context, MaterialPageRoute(builder: (_) => PlacePicker(title: title)));

  Future<void> _pickTime(bool ret) async {
    final r = await showTimePicker(context: context, initialTime: ret ? returnTime : time);
    if (r != null) setState(() => ret ? returnTime = r : time = r);
  }

  Future<void> _pickDate(bool start) async {
    final today = parseYmd(todayYmd());
    final r = await showDatePicker(context: context, initialDate: parseYmd(start ? startDate : date), firstDate: today, lastDate: today.add(Duration(days: start ? 60 : 90)));
    if (r != null) setState(() => start ? startDate = ymd(r) : date = ymd(r));
  }

  bool _step1Ok() {
    if (from == null || to == null) {
      toast(context, t('Choose pickup and drop'), error: true);
      return false;
    }
    if (kind == 'city' && from!['city'] == to!['city']) {
      toast(context, t('Pickup and drop are in the same city. Choose "Office commute" for rides inside a city'), error: true);
      return false;
    }
    if (kind == 'commute' && !days.contains('1')) {
      toast(context, t('Please choose the days'), error: true);
      return false;
    }
    return true;
  }

  Future<void> _publish() async {
    final p = int.tryParse(price.text.trim());
    if (p == null || p < 0 || p > 5000) return toast(context, t('Enter a price per seat'), error: true);
    setState(() => busy = true);
    final body = {
      'kind': kind,
      'fromName': from!['full'],
      'fromCity': from!['city'],
      'toName': to!['full'],
      'toCity': to!['city'],
      'stops': [for (final s in stops) {'name': s['full']}],
      'time': _hhmm(time),
      if (kind == 'city') 'date': date,
      if (kind == 'commute') ...{'days': days, 'startDate': startDate, if (withReturn) 'returnTime': _hhmm(returnTime)},
      'seats': seats,
      'price': p,
      'instant': instant,
      'ladiesOnly': ladies,
      'noSmoking': noSmoking,
      'ac': ac,
      'pets': pets,
      'notes': notes.text.trim(),
    };
    final ok = await act(context, () => Api.post('/rides', body));
    if (mounted) setState(() => busy = false);
    if (ok && mounted) {
      toast(context, t('Your ride is live! Passengers can book now.'));
      Navigator.pop(context);
      HomeShell.go(1);
    }
  }

  Widget _placeField(String label, Place? p, IconData icon, VoidCallback onTap) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FieldLabel(label),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: InputDecorator(
            decoration: InputDecoration(prefixIcon: Icon(icon, color: C.brand)),
            child: Text(p == null ? t('Choose place') : p['full'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p == null ? C.faint : C.ink)),
          ),
        ),
      ]);

  Widget _tapField(IconData icon, String text, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: InputDecorator(decoration: InputDecoration(prefixIcon: Icon(icon, size: 20)), child: Text(text)),
      );

  Widget _toggle(IconData i, String label, bool v, ValueChanged<bool> on) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        secondary: Icon(i, color: C.muted),
        title: Text(t(label), style: const TextStyle(fontSize: 14)),
        value: v,
        activeColor: Colors.white,
        activeTrackColor: C.brand,
        onChanged: on,
      );

  @override
  Widget build(BuildContext context) {
    final female = Session.i.me?['gender'] == 'female';
    const dayNames = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: step == 1 ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => step = 0)) : null,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('Offer a ride')),
          Text(step == 0 ? t('Step 1 of 2 · Route & time') : t('Step 2 of 2 · Seats & price'), style: const TextStyle(fontSize: 12, color: C.muted, fontWeight: FontWeight.w400)),
        ]),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(value: step == 0 ? 0.5 : 1, minHeight: 4, color: C.brand, backgroundColor: const Color(0xFFEEF2F0)),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: step == 0
            ? [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: const Color(0xFFEEF2F0), borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    for (final k in ['city', 'commute'])
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => kind = k),
                          child: Container(
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: kind == k ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(11)),
                            child: Text(t(k == 'city' ? 'City to city' : 'Office commute'),
                                style: TextStyle(fontWeight: kind == k ? FontWeight.w700 : FontWeight.w400, color: kind == k ? C.green : C.muted)),
                          ),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 14),
                _placeField(t('Pickup'), from, Icons.trip_origin, () async {
                  final p = await _place(t('Pickup'));
                  if (p != null) setState(() => from = p);
                }),
                const SizedBox(height: 10),
                _placeField(t('Drop'), to, Icons.place, () async {
                  final p = await _place(t('Drop'));
                  if (p != null) setState(() => to = p);
                }),
                for (var i = 0; i < stops.length; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.more_vert, color: C.brand),
                    title: Text(stops[i]['full'] as String, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => stops.removeAt(i))),
                  ),
                if (stops.length < 3)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () async {
                        final p = await _place(t('Stop on the way'));
                        if (p != null) setState(() => stops.add(p));
                      },
                      icon: const Icon(Icons.add_circle_outline),
                      label: Text(t('Add a stop on the way')),
                    ),
                  ),
                if (kind == 'commute') ...[
                  FieldLabel(t('Repeat on')),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    for (var i = 0; i < 7; i++)
                      GestureDetector(
                        onTap: () => setState(() {
                          final c = days.split('');
                          c[i] = c[i] == '1' ? '0' : '1';
                          days = c.join();
                        }),
                        child: Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: days[i] == '1' ? C.green : Colors.white,
                            border: days[i] == '1' ? null : Border.all(color: C.field, width: 1.5),
                          ),
                          child: Text(dayNames[i], style: TextStyle(fontWeight: FontWeight.w700, color: days[i] == '1' ? Colors.white : C.muted)),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 12),
                ],
                Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [FieldLabel(t('Leave at')), _tapField(Icons.schedule, niceTime(_hhmm(time)), () => _pickTime(false))])),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      FieldLabel(t(kind == 'city' ? 'Date' : 'Starting')),
                      _tapField(Icons.calendar_today_outlined, niceDate(kind == 'city' ? date : startDate), () => _pickDate(kind != 'city')),
                    ]),
                  ),
                ]),
                if (kind == 'commute') ...[
                  const SizedBox(height: 12),
                  CardBox(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: Column(children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(t('Add return ride'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                        subtitle: withReturn && to != null && from != null ? Text('${shortPlace(to!['full'])} → ${shortPlace(from!['full'])}') : null,
                        value: withReturn,
                        activeColor: Colors.white,
                        activeTrackColor: C.brand,
                        onChanged: (v) => setState(() => withReturn = v),
                      ),
                      if (withReturn) Padding(padding: const EdgeInsets.only(bottom: 10), child: _tapField(Icons.schedule, '${t('Return at')} ${niceTime(_hhmm(returnTime))}', () => _pickTime(true))),
                    ]),
                  ),
                ],
                const SizedBox(height: 24),
                ElevatedButton(onPressed: () {
                    if (_step1Ok()) setState(() => step = 1);
                  }, child: Text(t('Next'))),
              ]
            : [
                CardBox(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t('Seats available'), style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(t('Keep the back seat comfortable'), style: const TextStyle(fontSize: 12, color: C.muted)),
                      ]),
                    ),
                    IconButton.outlined(onPressed: seats > 1 ? () => setState(() => seats--) : null, icon: const Icon(Icons.remove)),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('$seats', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
                    IconButton.outlined(onPressed: seats < 6 ? () => setState(() => seats++) : null, icon: const Icon(Icons.add, color: C.green)),
                  ]),
                ),
                const SizedBox(height: 14),
                FieldLabel(t('Price per seat')),
                TextField(
                  controller: price,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 4,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  decoration: const InputDecoration(prefixText: '₹ ', counterText: '', hintText: '0'),
                ),
                Text(t('Share only fuel and toll cost. HopHop is not for making profit.'), style: const TextStyle(fontSize: 12, color: C.muted)),
                const SizedBox(height: 14),
                FieldLabel(t('How should passengers book?')),
                Wrap(spacing: 8, children: [
                  SelectChip(t('Instant'), icon: Icons.bolt_rounded, on: instant, onTap: () => setState(() => instant = true)),
                  SelectChip(t('Review each request'), on: !instant, onTap: () => setState(() => instant = false)),
                ]),
                const SizedBox(height: 10),
                FieldLabel(t('Ride preferences')),
                if (female) _toggle(Icons.female_rounded, 'Ladies only', ladies, (v) => setState(() => ladies = v)),
                _toggle(Icons.smoke_free, 'No smoking', noSmoking, (v) => setState(() => noSmoking = v)),
                _toggle(Icons.ac_unit, 'AC on', ac, (v) => setState(() => ac = v)),
                _toggle(Icons.pets_outlined, 'Pets allowed', pets, (v) => setState(() => pets = v)),
                const SizedBox(height: 6),
                TextField(controller: notes, maxLines: 2, maxLength: 300, decoration: InputDecoration(hintText: t('Note for passengers (optional), e.g. small bags only'))),
                const SizedBox(height: 16),
                ElevatedButton(onPressed: busy ? null : _publish, child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)) : Text(t('Offer ride'))),
              ],
      ),
    );
  }
}
