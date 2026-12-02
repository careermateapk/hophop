import 'dart:async';

import 'package:flutter/material.dart';

import '../i18n.dart';
import '../session.dart';
import '../theme.dart';
import 'chats.dart';
import 'offer.dart';
import 'profile.dart';
import 'search.dart';
import 'trips.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  static _HomeShellState? _current;
  /// Switch to a tab from anywhere: 0 Home, 1 My trips, 3 Chats, 4 Me.
  static void go(int tab) => _current?.select(tab);
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int tab = 0;
  Timer? timer;
  final tripsKey = GlobalKey<TripsTabState>();
  final chatsKey = GlobalKey<ChatsTabState>();

  @override
  void initState() {
    super.initState();
    HomeShell._current = this;
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(seconds: 45), (_) => Session.i.refresh().catchError((_) {}));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) Session.i.refresh().catchError((_) {});
  }

  @override
  void dispose() {
    timer?.cancel();
    if (HomeShell._current == this) HomeShell._current = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void select(int i) {
    if (i == 2) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const OfferEntry()));
      return;
    }
    setState(() => tab = i);
    if (i == 1) tripsKey.currentState?.reload();
    if (i == 3) chatsKey.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: tab == 0 ? 0 : tab == 1 ? 1 : tab == 3 ? 2 : 3, children: [
        const SearchTab(),
        TripsTab(key: tripsKey),
        ChatsTab(key: chatsKey),
        const ProfileTab(),
      ]),
      bottomNavigationBar: _Dock(tab: tab, onTap: select),
    );
  }
}

/// HopHop's own bottom bar: a floating dark dock with a raised "Offer ride" button.
class _Dock extends StatelessWidget {
  final int tab;
  final ValueChanged<int> onTap;
  const _Dock({required this.tab, required this.onTap});

  Widget _item(int i, IconData icon, String label) {
    final on = tab == i;
    return Semantics(
      button: true,
      label: label,
      selected: on,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => onTap(i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 44,
          padding: EdgeInsets.symmetric(horizontal: on ? 14 : 10),
          decoration: BoxDecoration(color: on ? C.yellow : Colors.transparent, borderRadius: BorderRadius.circular(22)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: on ? 20 : 23, color: on ? C.ink : const Color(0xFFCBD5E1)),
            if (on) ...[const SizedBox(width: 6), Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: C.ink))],
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SizedBox(
        height: 104,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Container(
              height: 66,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: C.ink,
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [BoxShadow(color: Color(0x400F172A), blurRadius: 20, offset: Offset(0, 8))],
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                _item(0, Icons.home_rounded, t('Home')),
                _item(1, Icons.confirmation_number_outlined, t('My trips')),
                const SizedBox(width: 64),
                _item(3, Icons.chat_bubble_outline_rounded, t('Chats')),
                _item(4, Icons.person_outline_rounded, t('Me')),
              ]),
            ),
          ),
          Positioned(
            bottom: 26,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Semantics(
                button: true,
                label: t('Offer ride'),
                child: GestureDetector(
                  onTap: () => onTap(2),
                  child: Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: C.brand,
                      shape: BoxShape.circle,
                      border: Border.all(color: C.bg, width: 5),
                      boxShadow: const [BoxShadow(color: Color(0x59087A55), blurRadius: 14, offset: Offset(0, 6))],
                    ),
                    child: const Icon(Icons.add_rounded, color: Colors.white, size: 32),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(t('Offer ride'), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFFE2E8F0))),
            ]),
          ),
        ]),
      ),
    );
  }
}
