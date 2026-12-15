import 'package:material_ui/material_ui.dart';

import '../config/app_config.dart';
import '../models/assistant.dart';
import '../models/user.dart';
import '../services/api_client.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../services/storage.dart';

class AppSession extends ChangeNotifier {
  AppSession(this._storage)
      : _api = ApiService(
          ApiClient(
            baseUrl: _storage.baseUrl ?? AppConfig.defaultApiBase,
            token: _storage.token,
            timeout: AppConfig.apiTimeout,
          ),
        ),
        _themeMode = _storage.themeMode,
        _baseUrl = _storage.baseUrl ?? AppConfig.defaultApiBase;

  final AppStorage _storage;
  ApiService _api;

  String _baseUrl;
  String _themeMode;
  User? _user;
  BackendConfig? _config;
  AiStatus? _aiStatus;
  bool _booting = true;
  bool _authenticated = false;
  int _unreadCount = 0;

  ApiService get api => _api;
  String get baseUrl => _baseUrl;
  String get themeMode => _themeMode;
  User? get user => _user;
  bool get isAuthenticated => _authenticated;
  bool get booting => _booting;
  int get unreadCount => _unreadCount;
  BackendConfig get config => _config ?? BackendConfig.fallback;
  AiStatus? get aiStatus => _aiStatus;

  ThemeMode get themeModeValue {
    switch (_themeMode) {
      case 'light':
        return ThemeMode.light;
      case 'system':
        return ThemeMode.system;
      default:
        return ThemeMode.dark;
    }
  }

  bool get onboardingComplete => _storage.onboardingComplete;

  Future<void> bootstrap() async {
    _booting = true;
    notifyListeners();
    if (_storage.token != null) {
      try {
        _user = await _api.me();
        _authenticated = true;
        await _refreshSupportingData();
      } catch (error) {
        // Token invalid or server unreachable: keep user signed out but keep it
        // graceful so the login screen can still be shown.
        _authenticated = false;
        _user = null;
        if (error is ApiException && error.isUnauthorized) {
          await _storage.setToken(null);
          _rebuildClient();
        }
      }
    }
    _booting = false;
    notifyListeners();
  }

  Future<void> _refreshSupportingData() async {
    try {
      _config = await _api.config();
    } catch (_) {}
    try {
      _aiStatus = await _api.aiStatus();
    } catch (_) {}
    try {
      _unreadCount = await _api.unreadCount();
    } catch (_) {}
    notifyListeners();
  }

  void _rebuildClient({String? token}) {
    _api = ApiService(
      ApiClient(
        baseUrl: _baseUrl,
        token: token ?? _storage.token,
        timeout: AppConfig.apiTimeout,
      ),
    );
  }

  Future<void> login({required String email, required String password, bool remember = true}) async {
    final result = await _api.login(email: email, password: password);
    if (remember) await _storage.setToken(result.token);
    await _storage.setLastEmail(email);
    _rebuildClient(token: result.token);
    _user = result.user;
    _authenticated = true;
    notifyListeners();
    await _refreshSupportingData();
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    String? phone,
    String? city,
    String? state,
  }) async {
    final result = await _api.register(
      fullName: fullName,
      email: email,
      password: password,
      phone: phone,
      city: city,
      state: state,
    );
    await _storage.setToken(result.token);
    await _storage.setLastEmail(email);
    _rebuildClient(token: result.token);
    _user = result.user;
    _authenticated = true;
    notifyListeners();
    await _refreshSupportingData();
  }

  Future<void> refreshUser() async {
    try {
      _user = await _api.me();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> updateProfile(Map<String, dynamic> payload) async {
    _user = await _api.updateProfile(payload);
    if (payload.containsKey('theme_preference')) {
      final theme = payload['theme_preference']?.toString();
      if (theme != null) {
        _themeMode = theme;
        await _storage.setThemeMode(theme);
      }
    }
    notifyListeners();
  }

  Future<void> setThemeMode(String mode) async {
    _themeMode = mode;
    await _storage.setThemeMode(mode);
    notifyListeners();
    if (_authenticated) {
      try {
        _user = await _api.updateProfile({'theme_preference': mode});
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<void> setBaseUrl(String url) async {
    final cleaned = url.trim().replaceAll(RegExp(r'/+$'), '');
    _baseUrl = cleaned.isEmpty ? AppConfig.defaultApiBase : cleaned;
    await _storage.setBaseUrl(_baseUrl);
    _rebuildClient();
    notifyListeners();
    await _refreshSupportingData();
  }

  Future<AiStatus> refreshAiStatus() async {
    _aiStatus = await _api.aiStatus();
    notifyListeners();
    return _aiStatus!;
  }

  Future<BackendConfig> refreshConfig() async {
    _config = await _api.config();
    notifyListeners();
    return _config!;
  }

  Future<void> logout() async {
    await _api.logout();
    await _storage.clearSession();
    _user = null;
    _authenticated = false;
    _unreadCount = 0;
    _rebuildClient(token: null);
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    await _storage.completeOnboarding();
    notifyListeners();
  }

  void setUnreadCount(int count) {
    if (_unreadCount == count) return;
    _unreadCount = count;
    notifyListeners();
  }

  Future<void> refreshUnreadCount() async {
    try {
      final count = await _api.unreadCount();
      setUnreadCount(count);
    } catch (_) {}
  }

  String? get lastEmail => _storage.lastEmail;
}
