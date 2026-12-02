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
    timer = Timer.periodic(const Duration(seconds: 30), (_) => Session.i.refresh().catchError((_) {}));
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

/// HopHop's own bottom bar: five equal slots, a label under every icon,
/// and a raised "Offer ride" button that owns the middle slot.
class _Dock extends StatelessWidget {
  final int tab;
  final ValueChanged<int> onTap;
  const _Dock({required this.tab, required this.onTap});

  Widget _item(int i, IconData icon, String label) {
    final on = tab == i;
    return Expanded(
      child: Semantics(
        button: true,
        label: label,
        selected: on,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => onTap(i),
          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              width: 50,
              height: 30,
              decoration: BoxDecoration(color: on ? C.mint : Colors.transparent, borderRadius: BorderRadius.circular(15)),
              child: Icon(icon, size: 22, color: on ? C.green : const Color(0xFF64748B)),
            ),
            const SizedBox(height: 3),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? C.green : const Color(0xFF64748B))),
            const SizedBox(height: 9),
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
        height: 108,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
          Positioned(
            left: 12,
            right: 12,
            bottom: 10,
            child: Container(
              height: 72,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: C.line),
                boxShadow: const [BoxShadow(color: Color(0x1F0F172A), blurRadius: 24, offset: Offset(0, 8))],
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _item(0, Icons.home_rounded, t('Home')),
                _item(1, Icons.confirmation_number_outlined, t('My trips')),
                Expanded(
                  child: InkWell(
                    onTap: () => onTap(2),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Text(t('Offer ride'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: C.green)),
                      const SizedBox(height: 9),
                    ]),
                  ),
                ),
                _item(3, Icons.chat_bubble_outline_rounded, t('Chats')),
                _item(4, Icons.person_outline_rounded, t('Me')),
              ]),
            ),
          ),
          Positioned(
            bottom: 46,
            child: Semantics(
              button: true,
              label: t('Offer ride'),
              child: GestureDetector(
                onTap: () => onTap(2),
                child: Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: C.brand,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                    boxShadow: const [BoxShadow(color: Color(0x59087A55), blurRadius: 14, offset: Offset(0, 6))],
                  ),
                  child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
