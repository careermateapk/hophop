import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'session.dart';
import 'theme.dart';
import 'widgets.dart';
import 'screens/auth.dart';
import 'screens/shell.dart';
import 'screens/admin.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent));
  Session.i.start();
  runApp(const HopHopApp());
}

final navKey = GlobalKey<NavigatorState>();

class HopHopApp extends StatefulWidget {
  const HopHopApp({super.key});
  @override
  State<HopHopApp> createState() => _HopHopAppState();
}

class _HopHopAppState extends State<HopHopApp> {
  bool? _wasLoggedIn;

  @override
  void initState() {
    super.initState();
    Session.i.addListener(_onSession);
  }

  @override
  void dispose() {
    Session.i.removeListener(_onSession);
    super.dispose();
  }

  // On login/logout close any open screens, so the new home (or login) is on top.
  // The splash is not restarted, so the logo animation plays only once.
  void _onSession() {
    if (Session.i.loading) return;
    final now = Session.i.loggedIn;
    if (_wasLoggedIn != null && _wasLoggedIn != now) navKey.currentState?.popUntil((r) => r.isFirst);
    _wasLoggedIn = now;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Session.i,
      builder: (context, _) => MaterialApp(
        navigatorKey: navKey,
        title: isAdminApp ? 'HopHop Admin' : 'HopHop',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const Root(),
      ),
    );
  }
}

class Root extends StatefulWidget {
  const Root({super.key});
  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  static bool splashDone = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Session.i, builder: (context, _) => _screen());

  Widget _screen() {
    final s = Session.i;
    if (!splashDone || s.loading) {
      return SplashScreen(onDone: () => setState(() => splashDone = true));
    }
    if (!s.loggedIn) return const LoginScreen();
    if (isAdminApp) return const AdminHome();
    if (!s.profileComplete) return const ProfileSetupScreen();
    return const HomeShell();
  }
}

/// Animated logo: the rider arrives, the passenger hops in, both move on together.
class SplashScreen extends StatefulWidget {
  final VoidCallback onDone;
  const SplashScreen({super.key, required this.onDone});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void initState() {
    super.initState();
    a.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.green,
      body: AnimatedBuilder(
        animation: a,
        builder: (context, _) {
          final v = a.value;
          final word = Curves.easeOut.transform(((v - 0.55) / 0.2).clamp(0.0, 1.0));
          final tag = ((v - 0.68) / 0.15).clamp(0.0, 1.0);
          return Stack(children: [
            Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CustomPaint(size: const Size.square(170), painter: LogoPainter(t: (v / 0.7).clamp(0.0, 1.0), bg: C.green, tile: false)),
                const SizedBox(height: 18),
                Opacity(
                  opacity: word,
                  child: Transform.translate(offset: Offset(0, 14 * (1 - word)), child: const Wordmark(size: 46, onDark: true)),
                ),
                const SizedBox(height: 6),
                Opacity(
                  opacity: tag,
                  child: Text(isAdminApp ? 'Admin' : 'Share the ride. Split the cost.', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500)),
                ),
              ]),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 72,
              child: Center(
                child: Container(
                  width: 120,
                  height: 4,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(2)),
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: v,
                    child: Container(decoration: BoxDecoration(color: C.yellow, borderRadius: BorderRadius.circular(2))),
                  ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}
