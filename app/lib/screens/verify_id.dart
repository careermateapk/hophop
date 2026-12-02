import 'dart:convert';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../i18n.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';

/// ID types every member can verify with.
const idTypes = <String, (IconData, String, String, bool)>{
  // key: (icon, name, hint, needs back side)
  'aadhaar': (Icons.badge_outlined, 'Aadhaar card', 'Front and back', true),
  'dl': (Icons.directions_car_outlined, 'Driving licence', 'Needed if you want to drive', true),
  'passport': (Icons.menu_book_outlined, 'Passport', 'Photo page', false),
  'voter': (Icons.how_to_vote_outlined, 'Voter ID', 'Front and back', true),
  'pan': (Icons.credit_card_outlined, 'PAN card', 'Front only', false),
};

String idTypeName(String? k) => t(idTypes[k]?.$2 ?? 'ID');

/// Opens the right screen for the member's current ID status.
class IdVerifyEntry extends StatelessWidget {
  const IdVerifyEntry({super.key});
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Session.i,
      builder: (context, _) {
        final me = Session.i.me ?? {};
        final status = (me['idStatus'] ?? 'none') as String;
        if (status == 'pending') return _IdStatusScreen(pending: true, type: me['idType'] as String?);
        if (status == 'approved') return _IdStatusScreen(pending: false, type: me['idType'] as String?);
        return _IdIntro(rejectedNote: status == 'rejected' ? me['idNote'] as String? : null);
      },
    );
  }
}

class _IdIntro extends StatelessWidget {
  final String? rejectedNote;
  const _IdIntro({this.rejectedNote});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, leading: const CloseButton()),
      body: ListView(padding: const EdgeInsets.fromLTRB(24, 0, 24, 24), children: [
        Text(t('Verify your ID'), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1.2)),
        const SizedBox(height: 12),
        Text(t('Members trust verified profiles more, and their bookings get accepted faster. It only takes a minute. Keep your ID ready.'),
            style: const TextStyle(fontSize: 15, color: C.muted, height: 1.5)),
        if (rejectedNote != null) ...[
          const SizedBox(height: 16),
          InfoBox('${t('Last time it was not approved')}: $rejectedNote', icon: Icons.error_outline, bg: const Color(0xFFFEF2F2), fg: C.red),
        ],
        const SizedBox(height: 28),
        const _ShieldArt(),
        const SizedBox(height: 28),
        _point(Icons.verified_user_outlined, t('A "Verified ID" badge on your profile')),
        _point(Icons.people_outline, t('For passengers and drivers')),
        _point(Icons.lock_outline, t('Your ID is never shown to other members')),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: ElevatedButton(
            onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const _IdTypeScreen())),
            child: Text(t('Verify your ID')),
          ),
        ),
      ),
    );
  }

  Widget _point(IconData i, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          Container(width: 36, height: 36, decoration: const BoxDecoration(color: C.mint, shape: BoxShape.circle), child: Icon(i, size: 18, color: C.green)),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
        ]),
      );
}

class _ShieldArt extends StatelessWidget {
  const _ShieldArt();
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 190,
      child: Stack(alignment: Alignment.center, children: [
        Container(width: 280, height: 170, decoration: BoxDecoration(color: C.mint, borderRadius: BorderRadius.circular(90))),
        Positioned(
          left: 110,
          top: 8,
          child: Container(
            width: 110,
            height: 130,
            decoration: const ShapeDecoration(
              gradient: LinearGradient(colors: [C.brand, C.green], begin: Alignment.topLeft, end: Alignment.bottomRight),
              shape: _ShieldBorder(),
            ),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 56),
          ),
        ),
        Positioned(
          left: 60,
          bottom: 14,
          child: Container(
            width: 120,
            height: 76,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: const [BoxShadow(color: Color(0x220F172A), blurRadius: 16, offset: Offset(0, 6))]),
            child: Row(children: [
              Container(width: 28, height: 36, decoration: BoxDecoration(color: C.yellow, borderRadius: BorderRadius.circular(6))),
              const SizedBox(width: 8),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final w in [1.0, 0.7, 0.5])
                    FractionallySizedBox(
                      widthFactor: w,
                      child: Container(height: 6, margin: const EdgeInsets.only(bottom: 6), decoration: BoxDecoration(color: C.field, borderRadius: BorderRadius.circular(3))),
                    ),
                ]),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _ShieldBorder extends ShapeBorder {
  const _ShieldBorder();
  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect);
  @override
  Path getOuterPath(Rect r, {TextDirection? textDirection}) {
    final w = r.width, h = r.height;
    return Path()
      ..moveTo(r.left + w / 2, r.top)
      ..lineTo(r.right, r.top + h * 0.15)
      ..lineTo(r.right, r.top + h * 0.48)
      ..cubicTo(r.right, r.top + h * 0.75, r.left + w * 0.77, r.top + h * 0.92, r.left + w / 2, r.bottom)
      ..cubicTo(r.left + w * 0.23, r.top + h * 0.92, r.left, r.top + h * 0.75, r.left, r.top + h * 0.48)
      ..lineTo(r.left, r.top + h * 0.15)
      ..close();
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}
  @override
  ShapeBorder scale(double t) => this;
}

class _IdTypeScreen extends StatefulWidget {
  const _IdTypeScreen();
  @override
  State<_IdTypeScreen> createState() => _IdTypeScreenState();
}

class _IdTypeScreenState extends State<_IdTypeScreen> {
  String type = 'aadhaar';
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
        Text(t('Which ID will you use?'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(t('Choose one.'), style: const TextStyle(color: C.muted)),
        const SizedBox(height: 18),
        for (final e in idTypes.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => type = e.key),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: type == e.key ? const Color(0xFFF3FBF7) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: type == e.key ? C.green : C.line, width: 1.5),
                ),
                child: Row(children: [
                  Container(width: 42, height: 42, decoration: BoxDecoration(color: C.mint, borderRadius: BorderRadius.circular(12)), child: Icon(e.value.$1, color: C.green)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t(e.value.$2), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      Text(t(e.value.$3), style: const TextStyle(fontSize: 12, color: C.muted)),
                    ]),
                  ),
                  Icon(type == e.key ? Icons.radio_button_checked : Icons.radio_button_off, color: type == e.key ? C.green : C.faint),
                ]),
              ),
            ),
          ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: ElevatedButton.icon(
            onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => IdCaptureScreen(type: type))),
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(t('Open camera')),
          ),
        ),
      ),
    );
  }
}

class _Step {
  final String kind; // id_front, id_back, id_selfie
  final String title;
  final String hint;
  final bool selfie;
  const _Step(this.kind, this.title, this.hint, {this.selfie = false});
}

/// In-app camera with a card frame (or face oval for the selfie). Front → back → selfie.
class IdCaptureScreen extends StatefulWidget {
  final String type;
  const IdCaptureScreen({super.key, required this.type});
  @override
  State<IdCaptureScreen> createState() => _IdCaptureScreenState();
}

class _IdCaptureScreenState extends State<IdCaptureScreen> with WidgetsBindingObserver {
  late final List<_Step> steps;
  int step = 0;
  List<CameraDescription> cams = [];
  CameraController? cam;
  String? camError;
  Uint8List? shot; // photo waiting for "Use photo"
  bool busy = false;
  bool flash = false;

  @override
  void initState() {
    super.initState();
    final name = idTypeName(widget.type);
    final back = idTypes[widget.type]?.$4 ?? false;
    steps = [
      _Step('id_front', '${t('Front of your')} $name', t('Keep all 4 corners inside the yellow frame')),
      if (back) _Step('id_back', '${t('Back of your')} $name', t('Turn the card over')),
      _Step('id_selfie', t('Now a selfie'), t('Keep your face inside the circle, in good light'), selfie: true),
    ];
    WidgetsBinding.instance.addObserver(this);
    _openCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    cam?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.inactive) {
      cam?.dispose();
      cam = null;
    } else if (s == AppLifecycleState.resumed && cam == null && shot == null) {
      _openCamera();
    }
  }

  Future<void> _openCamera() async {
    try {
      if (cams.isEmpty) cams = await availableCameras();
      final want = steps[step].selfie ? CameraLensDirection.front : CameraLensDirection.back;
      final d = cams.firstWhere((c) => c.lensDirection == want, orElse: () => cams.first);
      final old = cam;
      cam = null;
      if (mounted) setState(() {});
      await old?.dispose();
      final c = CameraController(d, ResolutionPreset.high, enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        cam = c;
        camError = null;
        flash = false;
      });
    } catch (e) {
      if (mounted) setState(() => camError = '$e');
    }
  }

  Future<void> _take() async {
    final c = cam;
    if (c == null || !c.value.isInitialized || c.value.isTakingPicture) return;
    try {
      final x = await c.takePicture();
      final b = await x.readAsBytes();
      setState(() => shot = b);
    } catch (e) {
      if (mounted) toast(context, t('Photo could not be taken. Please try again'), error: true);
    }
  }

  Future<void> _fromPhone(ImageSource src) async {
    final x = await ImagePicker().pickImage(
      source: src,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 80,
      preferredCameraDevice: steps[step].selfie ? CameraDevice.front : CameraDevice.rear,
    );
    if (x == null) return;
    final b = await x.readAsBytes();
    if (mounted) setState(() => shot = b);
  }

  Future<void> _use() async {
    final b = shot;
    if (b == null) return;
    if (b.length > 1100000) {
      toast(context, t('Photo is too big. Please take it again'), error: true);
      return;
    }
    setState(() => busy = true);
    final ok = await act(context, () => Api.put('/id/files/${steps[step].kind}', {'base64': base64Encode(b)}));
    if (!mounted) return;
    setState(() => busy = false);
    if (!ok) return;
    if (step < steps.length - 1) {
      final lensChanges = steps[step + 1].selfie != steps[step].selfie;
      setState(() {
        step++;
        shot = null;
      });
      if (lensChanges || cam == null) _openCamera();
    } else {
      await cam?.dispose();
      cam = null;
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => _IdSubmitScreen(type: widget.type)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = steps[step];
    final c = cam;
    return Scaffold(
      backgroundColor: const Color(0xFF0B0F0D),
      body: SafeArea(
        child: Column(children: [
          Row(children: [
            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white)),
            const Spacer(),
            Text('${t('Step')} ${step + 1} / ${steps.length}', style: const TextStyle(color: Color(0xFFA7B5AE), fontSize: 13)),
            const SizedBox(width: 16),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
            child: Text(shot != null ? t('Is everything clear and readable?') : s.title,
                textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700, height: 1.3)),
          ),
          const SizedBox(height: 6),
          Text(shot != null ? t('No blur, no glare, all text visible') : s.hint, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFA7B5AE), fontSize: 13)),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < steps.length; i++)
              Container(width: 28, height: 4, margin: const EdgeInsets.symmetric(horizontal: 3), decoration: BoxDecoration(color: i <= step ? C.yellow : const Color(0xFF3A4540), borderRadius: BorderRadius.circular(2))),
          ]),
          const SizedBox(height: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: shot != null
                    ? Container(color: Colors.black, alignment: Alignment.center, child: Image.memory(shot!, fit: BoxFit.contain))
                    : camError != null
                        ? _noCamera()
                        : c == null || !c.value.isInitialized
                            ? const Center(child: CircularProgressIndicator(color: C.yellow))
                            : Stack(fit: StackFit.expand, children: [
                                FittedBox(
                                  fit: BoxFit.cover,
                                  child: SizedBox(
                                    width: c.value.previewSize?.height ?? 720,
                                    height: c.value.previewSize?.width ?? 1280,
                                    child: CameraPreview(c),
                                  ),
                                ),
                                CustomPaint(painter: _FramePainter(selfie: s.selfie)),
                              ]),
              ),
            ),
          ),
          if (s.kind == 'id_front' && widget.type == 'aadhaar' && shot == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Text(t('Tip: a masked Aadhaar (only last 4 digits visible) is safer.'), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFD5E0DA), fontSize: 12)),
            ),
          const SizedBox(height: 16),
          SizedBox(
            height: 96,
            child: shot != null
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    child: Row(children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                          onPressed: busy ? null : () => setState(() => shot = null),
                          child: Text(t('Retake')),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: busy ? null : _use,
                          child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)) : Text(t('Use photo')),
                        ),
                      ),
                    ]),
                  )
                : Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    _round(
                      s.selfie ? Icons.photo_camera_front_outlined : Icons.photo_library_outlined,
                      () => _fromPhone(s.selfie || camError != null ? ImageSource.camera : ImageSource.gallery),
                      s.selfie ? t('Phone camera') : t('Gallery'),
                    ),
                    GestureDetector(
                      onTap: camError != null ? () => _fromPhone(ImageSource.camera) : _take,
                      child: Container(
                        width: 76,
                        height: 76,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 5)),
                        child: const DecoratedBox(decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
                      ),
                    ),
                    _round(flash ? Icons.flash_on : Icons.flash_off, s.selfie || c == null
                        ? null
                        : () async {
                            try {
                              await c.setFlashMode(flash ? FlashMode.off : FlashMode.torch);
                              setState(() => flash = !flash);
                            } catch (_) {}
                          }, t('Light')),
                  ]),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Widget _round(IconData i, VoidCallback? onTap, String label) => Opacity(
        opacity: onTap == null ? 0.3 : 1,
        child: GestureDetector(
          onTap: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0xFF26302C), borderRadius: BorderRadius.circular(14)), child: Icon(i, color: Colors.white, size: 22)),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(color: Color(0xFFA7B5AE), fontSize: 11)),
          ]),
        ),
      );

  Widget _noCamera() => Container(
        color: const Color(0xFF1C2421),
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.no_photography_outlined, color: Colors.white70, size: 48),
          const SizedBox(height: 12),
          Text(t('Camera could not open here. Allow camera permission, or use the phone camera.'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: () => _fromPhone(ImageSource.camera), child: Text(t('Use phone camera'))),
          TextButton(onPressed: _openCamera, child: Text(t('Try again'), style: const TextStyle(color: C.yellow))),
        ]),
      );
}

/// Darkens everything outside the card frame (or face oval) and draws yellow corners.
class _FramePainter extends CustomPainter {
  final bool selfie;
  _FramePainter({required this.selfie});
  @override
  void paint(Canvas canvas, Size size) {
    final Rect hole;
    if (selfie) {
      final w = size.width * 0.68;
      hole = Rect.fromCenter(center: Offset(size.width / 2, size.height * 0.45), width: w, height: w * 1.3);
    } else {
      final w = size.width * 0.88;
      hole = Rect.fromCenter(center: Offset(size.width / 2, size.height * 0.46), width: w, height: w / 1.586);
    }
    final shape = selfie ? (Path()..addOval(hole)) : (Path()..addRRect(RRect.fromRectAndRadius(hole, const Radius.circular(16))));
    final mask = Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), shape);
    canvas.drawPath(mask, Paint()..color = const Color(0x99000000));
    final p = Paint()
      ..color = C.yellow
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    if (selfie) {
      canvas.drawOval(hole, p);
      return;
    }
    const l = 30.0, r = 16.0;
    void corner(Offset o, double dx, double dy) {
      canvas.drawPath(
        Path()
          ..moveTo(o.dx, o.dy + dy * l)
          ..lineTo(o.dx, o.dy + dy * r)
          ..quadraticBezierTo(o.dx, o.dy, o.dx + dx * r, o.dy)
          ..lineTo(o.dx + dx * l, o.dy),
        p,
      );
    }

    corner(hole.topLeft, 1, 1);
    corner(hole.topRight, -1, 1);
    corner(hole.bottomLeft, 1, -1);
    corner(hole.bottomRight, -1, -1);
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.selfie != selfie;
}

class _IdSubmitScreen extends StatefulWidget {
  final String type;
  const _IdSubmitScreen({required this.type});
  @override
  State<_IdSubmitScreen> createState() => _IdSubmitScreenState();
}

class _IdSubmitScreenState extends State<_IdSubmitScreen> {
  bool agree = false;
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final back = idTypes[widget.type]?.$4 ?? false;
    final name = idTypeName(widget.type);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, automaticallyImplyLeading: false),
      body: ListView(padding: const EdgeInsets.fromLTRB(24, 0, 24, 24), children: [
        Text(t('All photos are ready'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        CardBox(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(children: [
            _done('$name – ${t('front')}'),
            if (back) _done('$name – ${t('back')}'),
            _done(t('Selfie')),
          ]),
        ),
        const SizedBox(height: 16),
        InkWell(
          onTap: () => setState(() => agree = !agree),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Checkbox(value: agree, activeColor: C.green, onChanged: (v) => setState(() => agree = v == true)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(t('I agree that HopHop checks these photos only to verify my identity. They are not shown to other members.'),
                    style: const TextStyle(fontSize: 13, color: C.muted)),
              ),
            ),
          ]),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: ElevatedButton(
            onPressed: busy || !agree
                ? null
                : () async {
                    setState(() => busy = true);
                    final ok = await act(context, () async {
                      await Api.post('/id/submit', {'type': widget.type, 'consent': true});
                      await Session.i.refresh();
                    });
                    if (!mounted) return;
                    setState(() => busy = false);
                    if (ok) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const IdVerifyEntry()));
                  },
            child: Text(t('Send for verification')),
          ),
        ),
      ),
    );
  }

  Widget _done(String s) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Container(width: 22, height: 22, decoration: const BoxDecoration(color: C.green, shape: BoxShape.circle), child: const Icon(Icons.check, size: 14, color: Colors.white)),
          const SizedBox(width: 12),
          Text(s, style: const TextStyle(fontSize: 14)),
        ]),
      );
}

class _IdStatusScreen extends StatelessWidget {
  final bool pending;
  final String? type;
  const _IdStatusScreen({required this.pending, this.type});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, leading: const CloseButton()),
      body: ListView(padding: const EdgeInsets.fromLTRB(24, 30, 24, 24), children: [
        Center(
          child: Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(color: pending ? C.amberBg : C.mint, shape: BoxShape.circle),
            child: Icon(pending ? Icons.hourglass_top_rounded : Icons.verified_user_rounded, size: 54, color: pending ? const Color(0xFFB45309) : C.green),
          ),
        ),
        const SizedBox(height: 20),
        Text(pending ? t('ID sent for checking') : t('Your ID is verified'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Text(
          pending
              ? t('Our team will check it within 24 hours. Meanwhile you can search and book rides.')
              : t('Your profile shows the "Verified ID" badge.'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, color: C.muted, height: 1.5),
        ),
        if (type != null) ...[
          const SizedBox(height: 16),
          Center(child: Pill(idTypeName(type), icon: Icons.badge_outlined, bg: pending ? C.amberBg : C.mint, fg: pending ? C.amber : C.green)),
        ],
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: ElevatedButton(onPressed: () => Navigator.pop(context), child: Text(t('OK'))),
        ),
      ),
    );
  }
}
