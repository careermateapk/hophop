import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';

/// Travel preferences: key → (icon, title, options as value → label).
const prefOptions = <String, (IconData, String, Map<String, String>)>{
  'chat': (Icons.chat_bubble_outline_rounded, 'Chatting', {'quiet': 'I prefer quiet', 'some': 'I chat when I feel like it', 'chatty': 'I love to chat'}),
  'music': (Icons.music_note_outlined, 'Music', {'none': 'Silence is golden', 'some': 'Depends on the mood', 'all': 'Music all the way'}),
  'smoking': (Icons.smoke_free_outlined, 'Smoking', {'no': 'No smoking, please', 'stops': 'Smoking breaks outside are OK', 'yes': 'Smoking is OK'}),
  'pets': (Icons.pets_outlined, 'Pets', {'no': 'No pets, please', 'some': 'Depends on the animal', 'yes': 'I love pets'}),
};

/// Small chips that show the travel preferences someone picked.
class PrefsChips extends StatelessWidget {
  final Map prefs;
  const PrefsChips(this.prefs, {super.key});
  @override
  Widget build(BuildContext context) {
    final items = [
      for (final e in prefOptions.entries)
        if (prefs[e.key] != null && e.value.$3[prefs[e.key]] != null) (e.value.$1, e.value.$3[prefs[e.key]]!),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 6, runSpacing: 6, children: [for (final i in items) Pill(t(i.$2), icon: i.$1, bg: const Color(0xFFF1F5F4), fg: C.muted)]);
  }
}

class BioScreen extends StatefulWidget {
  const BioScreen({super.key});
  @override
  State<BioScreen> createState() => _BioScreenState();
}

class _BioScreenState extends State<BioScreen> {
  late final ctl = TextEditingController(text: (Session.i.me?['bio'] ?? '') as String);
  bool busy = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Mini bio'))),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text(t('Tell other members a little about yourself'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(t('For example: what you do, where you often travel, what you like to talk about.'), style: const TextStyle(color: C.muted)),
        const SizedBox(height: 16),
        TextField(
          controller: ctl,
          maxLines: 5,
          maxLength: 300,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: t('I work in Gomti Nagar and travel to Kanpur on weekends. Love old Hindi songs!')),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: ElevatedButton(
            onPressed: busy
                ? null
                : () async {
                    setState(() => busy = true);
                    final ok = await act(context, () async {
                      final r = await Api.put('/me', {'bio': ctl.text.trim()});
                      Session.i.setMe(Map<String, dynamic>.from(r['user']));
                    });
                    if (!mounted) return;
                    setState(() => busy = false);
                    if (ok) Navigator.pop(context);
                  },
            child: Text(t('Save')),
          ),
        ),
      ),
    );
  }
}

class TravelPrefsScreen extends StatefulWidget {
  const TravelPrefsScreen({super.key});
  @override
  State<TravelPrefsScreen> createState() => _TravelPrefsScreenState();
}

class _TravelPrefsScreenState extends State<TravelPrefsScreen> {
  late final Map<String, dynamic> p = Map<String, dynamic>.from((Session.i.me?['prefs'] as Map?) ?? {});
  bool busy = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('Travel preferences'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
        for (final e in prefOptions.entries) ...[
          Row(children: [Icon(e.value.$1, color: C.green, size: 20), const SizedBox(width: 8), Text(t(e.value.$2), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))]),
          const SizedBox(height: 8),
          CardBox(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final o in e.value.$3.entries)
                InkWell(
                  onTap: () => setState(() => p[e.key] = o.key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Row(children: [
                      Expanded(child: Text(t(o.value), style: const TextStyle(fontSize: 14))),
                      Icon(p[e.key] == o.key ? Icons.radio_button_checked : Icons.radio_button_off, color: p[e.key] == o.key ? C.green : C.faint),
                    ]),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 18),
        ],
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: ElevatedButton(
            onPressed: busy
                ? null
                : () async {
                    setState(() => busy = true);
                    final ok = await act(context, () async {
                      final r = await Api.put('/me', {'prefs': p});
                      Session.i.setMe(Map<String, dynamic>.from(r['user']));
                    });
                    if (!mounted) return;
                    setState(() => busy = false);
                    if (ok) Navigator.pop(context);
                  },
            child: Text(t('Save')),
          ),
        ),
      ),
    );
  }
}
