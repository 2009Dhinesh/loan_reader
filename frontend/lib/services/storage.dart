import 'package:shared_preferences/shared_preferences.dart';

/// Persisted, user-scoped preferences and session token.
class AppStorage {
  AppStorage._(this._prefs);

  final SharedPreferences _prefs;

  static const _tokenKey = 'auth_token';
  static const _baseUrlKey = 'api_base_url';
  static const _themeKey = 'theme_mode';
  static const _onboardingKey = 'onboarding_complete';
  static const _lastEmailKey = 'last_email';

  static Future<AppStorage> create() async {
    final prefs = await SharedPreferences.getInstance();
    return AppStorage._(prefs);
  }

  String? get token => _prefs.getString(_tokenKey);

  Future<void> setToken(String? token) async {
    if (token == null || token.isEmpty) {
      await _prefs.remove(_tokenKey);
    } else {
      await _prefs.setString(_tokenKey, token);
    }
  }

  String? get baseUrl => _prefs.getString(_baseUrlKey);

  Future<void> setBaseUrl(String url) => _prefs.setString(_baseUrlKey, url);

  Future<void> clearBaseUrl() => _prefs.remove(_baseUrlKey);

  String get themeMode => _prefs.getString(_themeKey) ?? 'light';

  Future<void> setThemeMode(String mode) => _prefs.setString(_themeKey, mode);

  bool get onboardingComplete => _prefs.getBool(_onboardingKey) ?? false;

  Future<void> completeOnboarding() => _prefs.setBool(_onboardingKey, true);

  String? get lastEmail => _prefs.getString(_lastEmailKey);

  Future<void> setLastEmail(String email) => _prefs.setString(_lastEmailKey, email);

  Future<void> clearSession() async {
    await _prefs.remove(_tokenKey);
  }
}
