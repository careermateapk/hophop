import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../legal_text.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'profile.dart' show LegalScreen;

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool busy = false;
  bool agreed = false;

  Future<void> _login() async {
    if (!agreed && !isAdminApp) {
      toast(context, t('Please accept the Terms and Privacy Policy'), error: true);
      return;
    }
    setState(() => busy = true);
    try {
      await Session.i.loginWithGoogle();
    } catch (e) {
      if (mounted) toast(context, e, error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final note = Session.i.endedNote;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(24, 12, 24, 24), children: [
          if (!isAdminApp)
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => setState(() => I18n.lang = I18n.lang == 'en' ? 'hi' : 'en'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(border: Border.all(color: C.field), borderRadius: BorderRadius.circular(18)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.language, size: 16),
                    const SizedBox(width: 6),
                    Text(I18n.lang == 'en' ? 'English · हिन्दी' : 'हिन्दी · English', style: const TextStyle(fontSize: 13)),
                  ]),
                ),
              ),
            ),
          const SizedBox(height: 28),
          const Align(alignment: Alignment.centerLeft, child: HopLogo(size: 76)),
          const SizedBox(height: 22),
          Text(isAdminApp ? 'HopHop Admin' : t('Welcome to HopHop'), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1.2)),
          const SizedBox(height: 8),
          Text(
            isAdminApp ? 'Only HopHop admin Google accounts can log in here.' : t('Find a ride or share your empty seats. Log in with your Google account to continue.'),
            style: const TextStyle(color: C.muted, fontSize: 14),
          ),
          if (note != null) ...[const SizedBox(height: 16), InfoBox(t(note), icon: Icons.info_outline, bg: C.amberBg, fg: C.amber)],
          const SizedBox(height: 30),
          SizedBox(
            height: 56,
            child: OutlinedButton(
              onPressed: busy ? null : _login,
              style: OutlinedButton.styleFrom(
                foregroundColor: C.ink,
                side: const BorderSide(color: C.field, width: 1.5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const _GoogleG(),
                      const SizedBox(width: 12),
                      Text(t('Continue with Google'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    ]),
            ),
          ),
          if (!isAdminApp) ...[
            const SizedBox(height: 18),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Checkbox(value: agreed, activeColor: C.green, onChanged: (v) => setState(() => agreed = v == true)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Wrap(children: [
                    Text('${t('I am 18+ and I agree to the')} ', style: const TextStyle(fontSize: 13, color: C.muted)),
                    _link(t('Terms'), () => _open('Terms & Conditions', termsText)),
                    Text(' ${t('and')} ', style: const TextStyle(fontSize: 13, color: C.muted)),
                    _link(t('Privacy Policy'), () => _open('Privacy Policy', privacyText)),
                  ]),
                ),
              ),
            ]),
          ],
        ]),
      ),
    );
  }

  Widget _link(String text, VoidCallback onTap) =>
      GestureDetector(onTap: onTap, child: Text(text, style: const TextStyle(fontSize: 13, color: C.green, fontWeight: FontWeight.w700)));

  void _open(String title, String text) => Navigator.push(context, MaterialPageRoute(builder: (_) => LegalScreen(title: title, text: text)));
}

class _GoogleG extends StatelessWidget {
  const _GoogleG();
  @override
  Widget build(BuildContext context) => Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.line)),
        child: const Text('G', style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF4285F4), fontSize: 15)),
      );
}

/// First-time profile (and later "Edit profile").
class ProfileSetupScreen extends StatefulWidget {
  final bool edit;
  const ProfileSetupScreen({super.key, this.edit = false});
  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final me = Session.i.me ?? {};
  late final name = TextEditingController(text: (me['name'] ?? '') as String);
  late final phone = TextEditingController(text: (me['phone'] ?? '') as String);
  late String? gender = me['gender'] as String?;
  late String? dob = me['dob'] as String?;
  late String? photo = me['photo'] as String?;
  bool busy = false;
  bool photoBusy = false;

  Future<void> _pickPhoto() async {
    final b64 = await pickPhotoBase64(context);
    if (b64 == null) return;
    setState(() => photoBusy = true);
    await act(context, () async {
      final r = await Api.put('/me/photo', {'base64': b64});
      setState(() => photo = r['photo'] as String?);
      await Session.i.refresh();
    });
    if (mounted) setState(() => photoBusy = false);
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: dob != null ? parseYmd(dob!) : DateTime(now.year - 25, 1, 1),
      firstDate: DateTime(now.year - 100),
      lastDate: DateTime(now.year - 18, now.month, now.day),
      helpText: t('Date of birth'),
    );
    if (d != null) setState(() => dob = ymd(d));
  }

  Future<void> _save() async {
    if (name.text.trim().length < 2) return toast(context, t('Please enter your full name'), error: true);
    if (gender == null) return toast(context, t('Please choose gender'), error: true);
    if (dob == null) return toast(context, t('Please enter date of birth'), error: true);
    setState(() => busy = true);
    final ok = await act(context, () async {
      final r = await Api.put('/me', {'name': name.text.trim(), 'phone': phone.text.trim(), 'gender': gender, 'dob': dob});
      Session.i.setMe(Map<String, dynamic>.from(r['user']));
    });
    if (mounted) setState(() => busy = false);
    if (ok && widget.edit && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final approvedDriver = Session.i.driverStatus == 'approved';
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(t(widget.edit ? 'Edit profile' : 'Create your profile')),
        automaticallyImplyLeading: widget.edit,
        actions: [
          if (!widget.edit) TextButton(onPressed: () => Session.i.logout(), child: Text(t('Log out'))),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
        Center(
          child: GestureDetector(
            onTap: photoBusy ? null : _pickPhoto,
            child: Stack(children: [
              Container(
                width: 100,
                height: 100,
                decoration: const BoxDecoration(color: Color(0xFFEEF2F0), shape: BoxShape.circle),
                child: photo == null
                    ? const Icon(Icons.person_outline, size: 48, color: C.faint)
                    : Avatar(photo: photo, name: name.text, size: 100),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: C.green, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                  child: photoBusy
                      ? const Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.photo_camera, size: 16, color: Colors.white),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        Center(child: Text(t('A clear face photo builds trust'), style: const TextStyle(fontSize: 12, color: C.muted))),
        const SizedBox(height: 16),
        FieldLabel(t('Full name')),
        TextField(controller: name, textCapitalization: TextCapitalization.words, maxLength: 60, decoration: const InputDecoration(counterText: '')),
        const SizedBox(height: 10),
        FieldLabel(t('Mobile number')),
        TextField(
          controller: phone,
          keyboardType: TextInputType.phone,
          maxLength: 10,
          decoration: InputDecoration(prefixText: '+91  ', counterText: '', hintText: '98765 43210'),
        ),
        Text(t('Shown only to people with a confirmed booking with you'), style: const TextStyle(fontSize: 12, color: C.muted)),
        const SizedBox(height: 10),
        FieldLabel(t('Gender')),
        Wrap(spacing: 8, children: [
          for (final g in const ['male', 'female', 'other'])
            SelectChip(t(g[0].toUpperCase() + g.substring(1)), on: gender == g, onTap: approvedDriver && widget.edit ? null : () => setState(() => gender = g)),
        ]),
        const SizedBox(height: 4),
        Text(t('Needed for ladies-only rides'), style: const TextStyle(fontSize: 12, color: C.muted)),
        const SizedBox(height: 10),
        FieldLabel(t('Date of birth')),
        InkWell(
          onTap: _pickDob,
          borderRadius: BorderRadius.circular(14),
          child: InputDecorator(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.calendar_today_outlined, size: 20)),
            child: Text(dob == null ? t('Choose date') : niceDate(dob, relative: false).split(', ').last + ' ${parseYmd(dob!).year}'),
          ),
        ),
        const SizedBox(height: 28),
        ElevatedButton(
          onPressed: busy ? null : _save,
          child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)) : Text(t(widget.edit ? 'Save' : 'Continue')),
        ),
      ]),
    );
  }
}
