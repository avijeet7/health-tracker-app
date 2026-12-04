import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'models.dart';

enum SessionStatus { loading, signedOut, signedIn }

/// Who is logged in. The router listens to this to guard pages.
class Session extends ChangeNotifier {
  Session(this.api) {
    api.onUnauthorized = _expired;
  }

  final ApiClient api;
  SessionStatus status = SessionStatus.loading;
  User? user;

  Future<void> restore() async {
    await api.loadToken();
    if (!api.hasToken) {
      _set(SessionStatus.signedOut, null);
      return;
    }
    try {
      _set(SessionStatus.signedIn, await api.me());
    } on ApiException catch (e) {
      if (e.isUnauthorized) await api.clearLocalSession();
      // Offline at startup with a stored token: stay signed out until the user retries.
      _set(SessionStatus.signedOut, null);
    }
  }

  Future<void> login(String login, String password) async => _set(SessionStatus.signedIn, await api.login(login, password));

  Future<void> signup(String username, String email, String password) async =>
      _set(SessionStatus.signedIn, await api.signup(username, email, password));

  Future<void> logout() async {
    await api.logout();
    _set(SessionStatus.signedOut, null);
  }

  Future<void> deleteAccount(String password) async {
    await api.deleteAccount(password);
    _set(SessionStatus.signedOut, null);
  }

  void _expired() {
    if (status != SessionStatus.signedIn) return;
    api.clearLocalSession();
    _set(SessionStatus.signedOut, null);
  }

  void _set(SessionStatus s, User? u) {
    status = s;
    user = u;
    notifyListeners();
  }
}
