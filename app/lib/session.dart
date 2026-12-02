import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'api.dart';
import 'i18n.dart';

/// The logged-in person and app-wide state.
class Session extends ChangeNotifier {
  Session._();
  static final Session i = Session._();

  Map<String, dynamic>? me;
  int unread = 0;
  /// Active festival theme from the Admin app: {key, lights, greeting} or null.
  Map<String, dynamic>? festival;
  /// Changes whenever admins add, edit, pause or delete an ad.
  String adsVersion = '';
  bool loading = true;
  String? endedNote;

  bool get loggedIn => me != null && Api.token != null;
  bool get profileComplete => me?['profileComplete'] == true;
  String get driverStatus => (me?['driverStatus'] ?? 'none') as String;
  String get firstName => ((me?['name'] ?? '') as String).split(' ').first;

  Future<void> start() async {
    Api.onLoggedOut = () {
      me = null;
      endedNote = 'Please log in again';
      notifyListeners();
    };
    await Api.load();
    if (Api.token != null) {
      try {
        await refresh();
      } on ApiError catch (e) {
        if (e.status == 401 || e.status == 403) {
          await Api.saveToken(null);
          me = null;
          if (e.status == 403) endedNote = e.message;
        }
      } catch (_) {}
    }
    loading = false;
    notifyListeners();
  }

  Future<void> refresh() async {
    final r = await Api.get('/me');
    me = Map<String, dynamic>.from(r['user']);
    unread = (r['unread'] ?? 0) as int;
    festival = r['festival'] == null ? null : Map<String, dynamic>.from(r['festival']);
    adsVersion = (r['adsVersion'] ?? '') as String;
    I18n.lang = (me?['lang'] ?? 'en') as String;
    notifyListeners();
  }

  void setMe(Map<String, dynamic> u) {
    // PUT responses don't carry reliability; keep the last known one.
    if (u['reliability'] == null && me?['reliability'] != null) u = {...u, 'reliability': me!['reliability']};
    me = u;
    I18n.lang = (u['lang'] ?? I18n.lang) as String;
    notifyListeners();
  }

  GoogleSignIn _google(String clientId) => GoogleSignIn(scopes: const ['email'], serverClientId: clientId);

  /// Google login. Returns null when the person closed the Google window.
  Future<bool> loginWithGoogle() async {
    final cfg = await Api.get('/config');
    final clientId = cfg['googleClientId'] as String?;
    if (clientId == null || clientId.isEmpty) {
      throw ApiError('Google login is not set up on the server yet');
    }
    final g = _google(clientId);
    try {
      await g.signOut();
    } catch (_) {}
    final GoogleSignInAccount? acc;
    try {
      acc = await g.signIn();
    } catch (e) {
      throw ApiError('Google login failed. Please try again ($e)');
    }
    if (acc == null) throw ApiError('Google login was not completed. If you chose an account, Google login setup (Android client) needs a check');
    final auth = await acc.authentication;
    final idToken = auth.idToken;
    if (idToken == null) throw ApiError('Google login failed. Please try again');
    final r = await Api.post('/auth/google', {'idToken': idToken});
    await Api.saveToken(r['token'] as String);
    endedNote = null;
    setMe(Map<String, dynamic>.from(r['user']));
    return true;
  }

  Future<void> logout() async {
    await Api.saveToken(null);
    me = null;
    unread = 0;
    try {
      final cfg = await Api.get('/config');
      final id = cfg['googleClientId'] as String?;
      if (id != null) await _google(id).signOut();
    } catch (_) {}
    notifyListeners();
  }
}
