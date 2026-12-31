import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'i18n.dart';

class Session extends ChangeNotifier {
  Session._();
  static final Session i = Session._();

  Map<String, dynamic>? user;
  bool checking = true;

  /// Lets the startup timeout drop the spinner without the app reaching into
  /// this notifier from outside the class.
  void endChecking() {
    checking = false;
    notifyListeners();
  }
  bool busy = false;
  String? errorMessage;

  bool get loggedIn => user != null;
  bool get isStudent => (user?['role'] ?? '') == 'student';

  /// Just the first name, for the greeting: «أهلاً محمد».
  String get firstName {
    final n = (user?['firstName'] ?? '').toString().trim();
    return n;
  }

  String get displayName {
    final u = user;
    if (u == null) return '';
    final n = '${u['firstName'] ?? ''} ${u['lastName'] ?? ''}'.trim();
    return n.isEmpty ? '${u['phone'] ?? ''}' : n;
  }

  /// Never let the splash hang on the network: the auth check is capped and
  /// `checking` always ends up false.
  Future<void> bootstrap(
      {Duration timeout = const Duration(seconds: 8)}) async {
    checking = true;
    notifyListeners();
    try {
      final me = await Api.get('/api/auth/me', timeout: timeout);
      final u = me['user'];
      if (u is Map && (u['role'] ?? '') == 'student') {
        user = Map<String, dynamic>.from(u);
        await _cacheUser();
      } else {
        user = null;
        await Api.clearCookies();
      }
    } on ApiException catch (e) {
      // The server said no (401/403): the session is over, so the student goes
      // back to the login screen instead of walking into a dead account.
      if (e.status == 401 || e.status == 403) {
        user = null;
        await Api.clearCookies();
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('masar.user.v1');
      } else {
        final cached = await _cachedUser();
        user =
            cached != null && (cached['role'] ?? '') == 'student' ? cached : null;
        if (user == null) await Api.clearCookies();
      }
    } catch (_) {
      // No network: the cached student keeps the app usable.
      final cached = await _cachedUser();
      user = cached != null && (cached['role'] ?? '') == 'student' ? cached : null;
      if (user == null) await Api.clearCookies();
    } finally {
      checking = false;
      notifyListeners();
    }
  }

  Future<void> login(String login, String password, bool remember) async {
    busy = true;
    errorMessage = null;
    notifyListeners();
    // Off = the cookie is not written to the phone at all.
    Api.persistCookies = remember;
    try {
      final res = await Api.post('/api/auth/login', {
        'login': login.trim(),
        'password': password,
        'remember': remember,
        'deviceId': Api.deviceId,
      });
      final u = res['user'];
      if (u is! Map) {
        throw ApiException(tr('تعذر تسجيل الدخول. جرب تاني.'));
      }
      final map = Map<String, dynamic>.from(u);
      if ((map['role'] ?? '') != 'student') {
        await Api.post('/api/auth/logout');
        await Api.clearCookies();
        throw ApiException(
            tr('التطبيق ده للطلبة بس. حساب المدرس أو المالك بيدخل من الموقع.'));
      }
      user = map;
      await _cacheUser();
      if (!remember) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('masar.cookies.v1');
      }
      // `remember` only asks the server to keep the session alive. The login
      // and the password are never written to the phone, and anything an older
      // build saved is deleted.
      await clearSavedLogin();
    } on ApiException catch (e) {
      errorMessage = e.message;
    } catch (e) {
      errorMessage = tr('تعذر تسجيل الدخول. جرب تاني.');
    }
    busy = false;
    notifyListeners();
  }

  Future<void> logout() async {
    busy = true;
    Api.persistCookies = true;
    notifyListeners();
    try {
      await Api.post('/api/auth/logout');
    } catch (_) {}
    await Api.clearCookies();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('masar.user.v1');
    user = null;
    busy = false;
    notifyListeners();
  }

  Future<String?> deleteAccount(String password) async {
    busy = true;
    notifyListeners();
    try {
      await Api.post('/api/app/account/delete', {'password': password});
      await Api.clearCookies();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('masar.user.v1');
      user = null;
      busy = false;
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      busy = false;
      notifyListeners();
      return e.message;
    } catch (_) {
      busy = false;
      notifyListeners();
      return tr('تعذر حذف الحساب');
    }
  }

  Future<void> refreshUser() async {
    try {
      final me = await Api.get('/api/auth/me');
      final u = me['user'];
      if (u is Map) {
        user = Map<String, dynamic>.from(u);
        await _cacheUser();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _cacheUser() async {
    final prefs = await SharedPreferences.getInstance();
    if (user == null) {
      await prefs.remove('masar.user.v1');
    } else {
      await prefs.setString('masar.user.v1', jsonEncode(user));
    }
  }

  Future<Map<String, dynamic>?> _cachedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('masar.user.v1');
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw);
      return j is Map ? Map<String, dynamic>.from(j) : null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, String>?> savedLogin() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('masar.savedLogin');
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw);
      if (j is Map) {
        return {
          'login': '${j['login'] ?? ''}',
          'password': '${j['password'] ?? ''}',
        };
      }
    } catch (_) {}
    return null;
  }

  static Future<void> clearSavedLogin() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('masar.savedLogin');
  }
}
