import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_models.dart';
import '../services/api_client.dart';

const String _kBaseUrlKey = 'birdsight_api_base_url';
const String _kTokenKey = 'birdsight_auth_token';

/// Loaded from `app/.env` via `flutter run --dart-define-from-file=.env` (gitignored).
const String kDefaultApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8000',
);

final sharedPrefsProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPrefsProvider must be overridden in main()');
});

class ServerConfigNotifier extends StateNotifier<String> {
  ServerConfigNotifier(this._prefs)
      : super(_prefs.getString(_kBaseUrlKey) ?? kDefaultApiBaseUrl);

  final SharedPreferences _prefs;

  Future<void> setBaseUrl(String url) async {
    final cleaned = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (cleaned.isEmpty) return;
    await _prefs.setString(_kBaseUrlKey, cleaned);
    state = cleaned;
  }
}

final apiBaseUrlProvider =
    StateNotifierProvider<ServerConfigNotifier, String>((ref) {
  return ServerConfigNotifier(ref.watch(sharedPrefsProvider));
});

class AuthState {
  const AuthState({
    this.token,
    this.user,
    this.isLoading = false,
    this.isInitializing = true,
    this.error,
  });

  final String? token;
  final UserProfile? user;
  final bool isLoading;
  final bool isInitializing;
  final String? error;

  bool get isAuthenticated => token != null && token!.isNotEmpty && user != null;

  AuthState copyWith({
    String? token,
    UserProfile? user,
    bool? isLoading,
    bool? isInitializing,
    String? error,
    bool clearToken = false,
    bool clearUser = false,
    bool clearError = false,
  }) =>
      AuthState(
        token: clearToken ? null : (token ?? this.token),
        user: clearUser ? null : (user ?? this.user),
        isLoading: isLoading ?? this.isLoading,
        isInitializing: isInitializing ?? this.isInitializing,
        error: clearError ? null : (error ?? this.error),
      );
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._ref, this._prefs) : super(const AuthState()) {
    _restoreSession();
  }

  final Ref _ref;
  final SharedPreferences _prefs;

  BirdSightApiClient _client({String? token}) => BirdSightApiClient(
        baseUrl: _ref.read(apiBaseUrlProvider),
        token: token ?? state.token,
      );

  Future<void> _restoreSession() async {
    final savedToken = _prefs.getString(_kTokenKey);
    if (savedToken == null || savedToken.isEmpty) {
      state = const AuthState(isInitializing: false);
      return;
    }
    try {
      final user = await _client(token: savedToken).getMe();
      state = AuthState(
        token: savedToken,
        user: user,
        isInitializing: false,
      );
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _prefs.remove(_kTokenKey);
        state = const AuthState(isInitializing: false);
      } else {
        // Offline / server unreachable: keep user on auth screen with clear note.
        state = AuthState(isInitializing: false, error: e.message);
      }
    }
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final (token, user) = await _client().login(
        email: email,
        password: password,
      );
      await _prefs.setString(_kTokenKey, token);
      state = AuthState(
        token: token,
        user: user,
        isInitializing: false,
      );
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(
        isLoading: false,
        isInitializing: false,
        error: e.message,
      );
      return false;
    }
  }

  Future<bool> signup(String displayName, String email, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final (token, user) = await _client().signup(
        displayName: displayName,
        email: email,
        password: password,
      );
      await _prefs.setString(_kTokenKey, token);
      state = AuthState(
        token: token,
        user: user,
        isInitializing: false,
      );
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(
        isLoading: false,
        isInitializing: false,
        error: e.message,
      );
      return false;
    }
  }

  void updateUser(UserProfile user) {
    state = state.copyWith(user: user);
  }

  Future<void> logout() async {
    final tok = state.token;
    if (tok != null && tok.isNotEmpty) {
      try {
        await _client(token: tok).logout();
      } catch (_) {
        // Stateless JWT logout still proceeds locally if offline.
      }
    }
    await _prefs.remove(_kTokenKey);
    state = const AuthState(isInitializing: false);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref, ref.watch(sharedPrefsProvider));
});

final apiClientProvider = Provider<BirdSightApiClient>((ref) {
  final baseUrl = ref.watch(apiBaseUrlProvider);
  final token = ref.watch(authProvider).token;
  return BirdSightApiClient(baseUrl: baseUrl, token: token);
});

final speciesCatalogProvider =
    FutureProvider<(int, int, List<SpeciesEntry>)>((ref) async {
  // Refetch when auth or server URL changes.
  ref.watch(authProvider);
  final client = ref.watch(apiClientProvider);
  return client.fetchSpecies();
});

final communitySightingsProvider =
    FutureProvider<List<SightingRecord>>((ref) async {
  final client = ref.watch(apiClientProvider);
  return client.fetchCommunitySightings();
});

final profileSummaryProvider = FutureProvider<ProfileSummary>((ref) async {
  final auth = ref.watch(authProvider);
  if (!auth.isAuthenticated) {
    throw ApiException('Please log in to view your profile.');
  }
  final client = ref.watch(apiClientProvider);
  return client.fetchProfile();
});

final activeTabProvider = StateProvider<int>((ref) => 0);
