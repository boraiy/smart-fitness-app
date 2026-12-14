import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Result wrapper for every call to the Smart Fitness backend.
class ApiResult {
  final bool success;
  final String message;
  final dynamic data;
  final String? error;
  final int? statusCode;

  const ApiResult({
    required this.success,
    required this.message,
    this.data,
    this.error,
    this.statusCode,
  });

  factory ApiResult.failure(String message, {String? error, int? statusCode}) {
    return ApiResult(
      success: false,
      message: message,
      error: error,
      statusCode: statusCode,
    );
  }
}

/// Single entry point for the backend REST API and the live CV WebSocket.
///
/// Configure the server once with:
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000`
/// or from the in-app server dialog on the login screen.
class ApiService {
  ApiService._();

  // ==========================================================
  // Configuration
  // ==========================================================

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static const String _prefsBaseUrlKey = 'api_base_url';
  static const String _prefsUserIdKey = 'auth_user_id';
  static const String _prefsFullNameKey = 'auth_full_name';
  static const String _prefsEmailKey = 'auth_email';
  static const String _prefsUsernameKey = 'auth_username';
  static const String _prefsPhoneKey = 'auth_phone';
  static const String _prefsAccessTokenKey = 'auth_access_token';
  static const String _prefsRefreshTokenKey = 'auth_refresh_token';
  static const String _prefsOnboardingKey = 'onboarding_complete';
  static const String _prefsPlanKey = 'recommendation_plan';
  static const String _prefsProfileKey = 'onboarding_profile';
  static const String _prefsLastCvKey = 'last_cv_result';
  static const String _prefsCvCameraKey = 'cv_camera_direction';

  /// Optional override for the endpoint that lists exercises.
  /// `flutter run --dart-define=EXERCISES_PATH=/api/v1/exercises`
  static const String _envExercisesPath = String.fromEnvironment(
    'EXERCISES_PATH',
  );

  static String? _storedBaseUrl;
  static bool _loaded = false;

  /// Default URL used when nothing is configured.
  ///
  /// Android emulators reach the host machine through 10.0.2.2. A physical
  /// phone needs the computer's LAN address, which can be entered from the
  /// login screen or supplied through `--dart-define=API_BASE_URL=...`.
  static String get _defaultBaseUrl {
    if (kIsWeb) return 'http://127.0.0.1:8000';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://192.168.1.6:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  static String get baseUrl {
    final value =
        (_envBaseUrl.isNotEmpty ? _envBaseUrl : _storedBaseUrl) ??
        _defaultBaseUrl;
    return value.replaceAll(RegExp(r'/+$'), '');
  }

  static String get websocketBaseUrl {
    final uri = Uri.parse(baseUrl);
    return uri.replace(scheme: uri.scheme == 'https' ? 'wss' : 'ws').toString();
  }

  static Future<void> init() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _storedBaseUrl = prefs.getString(_prefsBaseUrlKey);
    _loaded = true;
  }

  /// Picks the first backend URL that actually answers `/health`.
  ///
  /// `10.0.2.2` only works inside the Android emulator. On a real phone it
  /// points nowhere, even though `curl localhost:8000` works on the computer.
  /// The LAN fallback below is the development machine address; an explicit
  /// `--dart-define=API_BASE_URL=...` still takes priority.
  static Future<void> detectBestBaseUrl({List<String>? candidates}) async {
    await init();

    final options = <String>[];
    void addCandidate(String value) {
      final clean = value.trim().replaceAll(RegExp(r'/+$'), '');
      if (clean.isNotEmpty && !options.contains(clean)) options.add(clean);
    }

    if (candidates != null) {
      for (final candidate in candidates) {
        addCandidate(candidate);
      }
    } else {
      addCandidate(_envBaseUrl);
      if (_storedBaseUrl != null) addCandidate(_storedBaseUrl!);
      if (defaultTargetPlatform == TargetPlatform.android) {
        addCandidate('http://192.168.1.6:8000');
        addCandidate('http://10.0.2.2:8000');
        addCandidate('http://192.168.1.3:8000');
      } else {
        addCandidate('http://127.0.0.1:8000');
      }
    }

    for (final candidate in options) {
      try {
        final response = await http
            .get(
              Uri.parse('$candidate/health'),
              headers: {'Accept': 'application/json'},
            )
            .timeout(const Duration(seconds: 2));

        if (response.statusCode >= 200 && response.statusCode < 300) {
          // Keep this in memory only; the user can still override it later.
          _storedBaseUrl = candidate;
          debugPrint('[API] auto-selected reachable server: $candidate');
          return;
        }
      } catch (_) {
        // Try the next candidate.
      }
    }

    debugPrint('[API] no reachable server found; keeping $baseUrl');
  }

  static Future<void> setBaseUrl(String value) async {
    final clean = value.trim().replaceAll(RegExp(r'/+$'), '');
    _storedBaseUrl = clean.isEmpty ? null : clean;
    final prefs = await SharedPreferences.getInstance();
    if (_storedBaseUrl == null) {
      await prefs.remove(_prefsBaseUrlKey);
    } else {
      await prefs.setString(_prefsBaseUrlKey, _storedBaseUrl!);
    }
  }

  // ==========================================================
  // Guest mode (authentication temporarily disabled)
  // ==========================================================

  /// The id used before the UUID switch. Kept only so old installs can be
  /// migrated in [ensureGuestSession].
  static const String _legacyGuestUserId = 'guest-demo';

  /// Stable id used by the model / CV pipeline while auth is disabled.
  /// It is a valid UUID so it also works when the Supabase `user_id` column is
  /// of type `uuid`. If that column has a foreign key to the users table, a
  /// row with this id must exist there.
  static const String guestUserId = '00000000-0000-0000-0000-000000000001';

  /// Makes sure pages that read the current session still find a user, so the
  /// onboarding → model → CV flow works without a login/register screen.
  static Future<void> ensureGuestSession() async {
    final prefs = await SharedPreferences.getInstance();
    final storedId = prefs.getString(_prefsUserIdKey) ?? '';
    if (storedId.isEmpty || storedId == _legacyGuestUserId) {
      await prefs.setString(_prefsUserIdKey, guestUserId);
    }
    if ((prefs.getString(_prefsFullNameKey) ?? '').isEmpty) {
      await prefs.setString(_prefsFullNameKey, 'Guest Athlete');
    }
  }

  /// Backend URL settings, kept available outside the auth screens.
  static Future<void> showServerSettingsDialog(BuildContext context) async {
    final controller = TextEditingController(text: baseUrl);

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Backend server'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Use 10.0.2.2 for the Android emulator, or the computer LAN IP '
                'for a real phone (for example http://192.168.1.20:8000).',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'API base URL',
                  hintText: 'http://192.168.1.20:8000',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (result == null || result.trim().isEmpty) return;

    await setBaseUrl(result);

    if (!context.mounted) return;

    final connected = await testConnection();

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          connected
              ? 'Connected to $baseUrl'
              : 'Saved $baseUrl but the server did not respond.',
        ),
        backgroundColor: connected
            ? const Color(0xFF1B5E20)
            : const Color(0xFFB00020),
      ),
    );
  }

  /// Calls the backend health endpoint to validate the configured URL.
  static Future<bool> testConnection() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Base WebSocket route WITHOUT the exercise name.
  /// Prefer [liveSocketUrlFor], the backend route needs `/{exercise_name}`.
  static String get liveSocketUrl => '$websocketBaseUrl/api/v1/live/ws/track';

  /// Full WebSocket URL for one exercise, for example
  /// `ws://10.0.2.2:8000/api/v1/live/ws/track/squat`.
  /// Use a name taken from `supported_exercises` ([fetchExercises]).
  static String liveSocketUrlFor(
    String exercise, {
    String lang = 'en',
    String? userId,
  }) {
    final safeLang = lang == 'ar' ? 'ar' : 'en';
    final queryParams = <String, String>{
      'lang': safeLang,
      if (userId != null && userId.trim().isNotEmpty) 'user_id': userId.trim(),
    };
    final baseUri = Uri.parse('$liveSocketUrl/${Uri.encodeComponent(exercise)}');
    return baseUri.replace(queryParameters: queryParams).toString();
  }

  // ==========================================================
  // Session storage
  // ==========================================================

  static Future<void> saveSession(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    final userId = _asString(data['user_id']);
    final fullName = _asString(data['full_name']);
    final email = _asString(data['email']);
    final username = _asString(data['username']);
    final phone = _asString(data['phone']);
    final accessToken = _asString(data['access_token']);
    final refreshToken = _asString(data['refresh_token']);

    if (userId != null) await prefs.setString(_prefsUserIdKey, userId);
    if (fullName != null) await prefs.setString(_prefsFullNameKey, fullName);
    if (email != null) await prefs.setString(_prefsEmailKey, email);
    if (username != null) await prefs.setString(_prefsUsernameKey, username);
    if (phone != null) await prefs.setString(_prefsPhoneKey, phone);
    if (accessToken != null) {
      await prefs.setString(_prefsAccessTokenKey, accessToken);
    }
    if (refreshToken != null) {
      await prefs.setString(_prefsRefreshTokenKey, refreshToken);
    }

    final needsOnboarding = data['needs_onboarding'];
    if (needsOnboarding is bool) {
      await prefs.setBool(_prefsOnboardingKey, !needsOnboarding);
    }
  }

  static Future<Map<String, String?>> session() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'user_id': prefs.getString(_prefsUserIdKey),
      'full_name': prefs.getString(_prefsFullNameKey),
      'email': prefs.getString(_prefsEmailKey),
      'username': prefs.getString(_prefsUsernameKey),
      'phone': prefs.getString(_prefsPhoneKey),
      'access_token': prefs.getString(_prefsAccessTokenKey),
    };
  }

  static Future<String?> userId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefsUserIdKey);
  }

  static Future<String?> fullName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefsFullNameKey);
  }

  static Future<void> markOnboardingComplete() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsOnboardingKey, true);
  }

  static Future<bool> isOnboardingComplete() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefsOnboardingKey) ?? false;
  }

  static Future<void> savePlan(Map<String, dynamic> plan) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsPlanKey, jsonEncode(plan));
  }

  static Future<Map<String, dynamic>?> cachedPlan() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsPlanKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  // ==========================================================
  // Persisted onboarding answers / plan / CV results
  // ==========================================================

  /// Keeps the answers so the plan can be regenerated when the app reopens.
  static Future<void> saveProfile(Map<String, dynamic> profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsProfileKey, jsonEncode(profile));
  }

  static Future<Map<String, dynamic>?> cachedProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsProfileKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  /// Loads the cached plan. `force: true` ALWAYS calls the model again, even
  /// when an old cache exists but the onboarding answers were not saved.
  static Future<Map<String, dynamic>?> ensurePlan({bool force = false}) async {
    final cached = await cachedPlan();
    if (cached != null && !force) return cached;

    final storedProfile = await cachedProfile();
    if (storedProfile == null && !force) return null;

    // Old installs may have a cached plan but no saved answers. Use demo
    // answers so the refresh button still reaches the real model endpoint.
    final profile =
        storedProfile ??
        <String, dynamic>{
          'age': 26,
          'gender': 'Male',
          'weight_kg': 75,
          'height_cm': 175,
          'goal': 'Build Muscle',
        };

    if (storedProfile == null) {
      final message =
          '[Plan] no saved answers found; using demo values for refresh';
      // ignore: avoid_print
      print(message);
    }

    final currentUserId = await userId() ?? guestUserId;
    final age = (profile['age'] as num?)?.toInt() ?? 26;
    final gender = profile['gender']?.toString() ?? 'Male';
    final weightKg = (profile['weight_kg'] as num?)?.toDouble() ?? 75;
    final heightCm = (profile['height_cm'] as num?)?.toDouble() ?? 175;
    final goal = profile['goal']?.toString() ?? 'Build Muscle';

    // Extra inputs saved by the second onboarding screen. Old installs fall
    // back to the values the backend used before this screen existed.
    final fitnessLevel = _asString(profile['fitness_level']) ?? 'beginner';
    final rawLocation =
        (_asString(profile['training_location']) ?? 'gym').toLowerCase();
    final trainingLocation = rawLocation == 'home' ? 'home' : 'gym';
    final maxDays = trainingLocation == 'home' ? 6 : 5;
    final trainingDays =
        _readInt(profile['training_days'], 3).clamp(2, maxDays).toInt();
    final mealsPerDay =
        _readInt(profile['meals_per_day'], 4).clamp(3, 6).toInt();
    final minimumBudget = _readInt(profile['minimum_budget'], 0);
    final maximumBudget = _readInt(profile['maximum_budget'], 200);
    final currency = _asString(profile['currency']) ?? 'EGP';

    final message = force
        ? '[Plan] FORCE REFRESH — calling POST /api/v1/rec/recommend'
        : '[Plan] no cache, regenerating from saved answers';
    // ignore: avoid_print
    print(message);

    final result = await generateRecommendation(
      userId: currentUserId,
      age: age,
      gender: gender,
      weightKg: weightKg,
      heightCm: heightCm,
      goal: goal,
      fitnessLevel: fitnessLevel,
      trainingDays: trainingDays,
      trainingLocation: trainingLocation,
      mealsPerDay: mealsPerDay,
      minimumBudget: minimumBudget,
      maximumBudget: maximumBudget,
      currency: currency,
    );

    Map<String, dynamic>? plan;
    if (result.success && result.data is Map) {
      plan = Map<String, dynamic>.from(result.data as Map);
    } else {
      final fallback = await generateNutritionPlan(
        age: age,
        gender: gender,
        weightKg: weightKg,
        heightCm: heightCm,
      );
      if (fallback.success && fallback.data is Map) {
        plan = Map<String, dynamic>.from(fallback.data as Map);
      }
    }

    if (plan != null) {
      await savePlan(plan);
      final cachedMessage = '[Plan] cached model response: ${jsonEncode(plan)}';
      // ignore: avoid_print
      print(cachedMessage);
    } else if (force && cached != null) {
      // Keep the old UI alive when the server is down, but say why.
      plan = cached;
    }
    return plan;
  }

  static Future<String> cachedTrainingLocation() async {
    final profile = await cachedProfile();
    final raw = (_asString(profile?['training_location']) ?? '').toLowerCase();
    if (raw == 'home') return 'home';
    final plan = await cachedPlan();
    final planRaw = (_asString(plan?['training_location']) ?? '').toLowerCase();
    return planRaw == 'home' ? 'home' : 'gym';
  }

  /// Loads the CV exercise catalogue from the real backend endpoint.
  ///
  /// Source of truth: `GET /api/v1/live/info` (kept first for test & client
  /// compatibility; enriches names with `video_urls` when present) with fallback
  /// to `GET /api/v1/live/exercises`.
  static Future<ApiResult> fetchExercises() async {
    await init();

    final candidates = <String>[
      if (_envExercisesPath.isNotEmpty) _envExercisesPath,
      '/api/v1/live/info',
      '/api/v1/live/exercises',
    ];

    for (final path in candidates) {
      final result = await _get(path, timeout: const Duration(seconds: 8));
      if (!result.success) continue;

      final data = result.data;
      dynamic exercises = data;
      Map<String, dynamic> videoMap = const {};
      if (data is Map<String, dynamic>) {
        exercises =
            data['supported_exercises'] ?? data['exercises'] ?? data['data'];
        if (data['video_urls'] is Map) {
          videoMap = Map<String, dynamic>.from(data['video_urls'] as Map);
        }
      }

      if (exercises is List && exercises.isNotEmpty) {
        final enriched = exercises.map((item) {
          if (item is String && videoMap.isNotEmpty) {
            final keyLower = item.trim().toLowerCase();
            final videoUrl = videoMap[keyLower]?.toString();
            if (videoUrl != null && videoUrl.isNotEmpty) {
              return <String, dynamic>{
                'key': item,
                'name': item,
                'video_url': videoUrl,
              };
            }
          }
          return item;
        }).toList(growable: false);

        debugPrint('[Exercises] loaded ${enriched.length} from $path');
        return ApiResult(
          success: true,
          message: result.message,
          data: enriched,
          statusCode: result.statusCode,
        );
      }
    }

    return ApiResult.failure(
      'The backend exercise catalogue did not answer. Using the built-in list.',
    );
  }

  /// Loads the isolated 16-exercise Home catalog with YouTube tutorial URLs.
  static Future<ApiResult> fetchHomeExercises() async {
    await init();
    final result = await _get(
      '/api/v1/rec/home/exercises',
      timeout: const Duration(seconds: 8),
    );
    if (result.success && result.data is List && (result.data as List).isNotEmpty) {
      debugPrint('[Exercises] loaded ${(result.data as List).length} home exercises');
      return result;
    }
    return ApiResult.failure(
      result.message.isEmpty ? 'Failed to load home exercises.' : result.message,
      error: result.error,
      statusCode: result.statusCode,
    );
  }

  static Future<void> saveLastCvResult(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsLastCvKey, jsonEncode(data));
  }

  static Future<Map<String, dynamic>?> lastCvResult() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsLastCvKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  /// Remembers the lens chosen on the live CV screen (`front` / `back`).
  static Future<void> saveCvCameraDirection(String direction) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsCvCameraKey, direction);
  }

  static Future<String?> cachedCvCameraDirection() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefsCvCameraKey);
  }

  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsUserIdKey);
    await prefs.remove(_prefsFullNameKey);
    await prefs.remove(_prefsEmailKey);
    await prefs.remove(_prefsUsernameKey);
    await prefs.remove(_prefsPhoneKey);
    await prefs.remove(_prefsAccessTokenKey);
    await prefs.remove(_prefsRefreshTokenKey);
    await prefs.remove(_prefsOnboardingKey);
    await prefs.remove(_prefsPlanKey);
  }

  // ==========================================================
  // Authentication
  // ==========================================================

  static Future<ApiResult> signup({
    required String username,
    required String email,
    required String phone,
    required String password,
  }) {
    return _post('/api/v1/auth/signup', {
      'full_name': username,
      'username': username,
      'email': email,
      'phone': phone,
      'password': password,
    }, timeout: const Duration(seconds: 30));
  }

  static Future<ApiResult> login({
    required String email,
    required String password,
  }) {
    return _post('/api/v1/auth/login', {
      'email': email,
      'password': password,
    }, timeout: const Duration(seconds: 30));
  }

  // ==========================================================
  // Onboarding + recommendation model
  // ==========================================================

  static Future<ApiResult> completeOnboarding({
    required String userId,
    required String fullName,
    required int age,
    required String gender,
    required double weightKg,
    required double heightCm,
    required String goal,
    String activityLevel = 'active',
  }) {
    return _post('/api/v1/auth/onboarding', {
      'user_id': userId,
      'full_name': fullName,
      'age': age,
      'gender': gender,
      'weight_kg': weightKg,
      'height_cm': heightCm,
      'activity_level': activityLevel,
      'fitness_goal': goal,
      'medical_conditions': <String>[],
      'equipment_available': <String>['None'],
    }, timeout: const Duration(seconds: 40));
  }

  /// Sends the same onboarding values to the recommendation / ML pipeline.
  ///
  /// The result is cached so other pages can use the generated plan without
  /// repeating the expensive model call.
  static Future<ApiResult> generateRecommendation({
    required String userId,
    required int age,
    required String gender,
    required double weightKg,
    required double heightCm,
    required String goal,
    String fitnessLevel = 'beginner',
    int trainingDays = 3,
    String trainingLocation = 'gym',
    int mealsPerDay = 4,
    int minimumBudget = 0,
    int maximumBudget = 200,
    String currency = 'EGP',
  }) {
    // The model call is slow. If a request is already running (for example
    // the one started by the onboarding page), every other caller waits for
    // the SAME request instead of sending a second one to the server.
    final running = _recommendInFlight;
    if (running != null) {
      debugPrint(
        '[API] recommend already running - waiting for the same request',
      );
      return running;
    }

    final safeLocation =
        trainingLocation.toLowerCase() == 'home' ? 'home' : 'gym';
    final safeDays =
        trainingDays.clamp(2, safeLocation == 'home' ? 6 : 5).toInt();

    final future = _runRecommendation({
      'user_id': userId,
      'height': heightCm,
      'weight': weightKg,
      'sex': gender.toLowerCase() == 'female' ? 'female' : 'male',
      'age': age,
      'fitness_level': fitnessLevel,
      'goal': _goalToModel(goal),
      'meals_per_day': mealsPerDay,
      'training_days': safeDays,
      'training_location': safeLocation,
      'minimum_budget': minimumBudget,
      'maximum_budget': maximumBudget,
      'currency': currency,
    });
    _recommendInFlight = future;
    return future.whenComplete(() => _recommendInFlight = null);
  }

  static Future<ApiResult>? _recommendInFlight;

  static Future<ApiResult> _runRecommendation(Map<String, dynamic> body) async {
    final result = await _post(
      '/api/v1/rec/recommend',
      body,
      timeout: const Duration(seconds: 120),
    );

    // Cache here so the plan is saved even if the page that asked for it was
    // already closed when the answer arrived.
    if (result.success && result.data is Map) {
      try {
        await savePlan(Map<String, dynamic>.from(result.data as Map));
        debugPrint('[Plan] model response cached');
      } catch (error) {
        debugPrint('[Plan] could not cache model response: $error');
      }
    }
    return result;
  }

  static String _goalToModel(String goal) {
    final value = goal.toLowerCase();
    if (value.contains('lose') || value.contains('cut')) return 'cutting';
    if (value.contains('build') ||
        value.contains('muscle') ||
        value.contains('bulk')) {
      return 'bulking';
    }
    return 'maintenance';
  }

  /// Deterministic BMR/TDEE + macro plan. Used as a fast fallback when the
  /// full recommendation pipeline is unavailable, and still persists its
  /// result in Supabase through the backend.
  static Future<ApiResult> generateNutritionPlan({
    required int age,
    required String gender,
    required double weightKg,
    required double heightCm,
    String activityLevel = 'active',
  }) {
    return _post('/api/v1/nutrition/generate-plan', {
      'weight_kg': weightKg,
      'height_cm': heightCm,
      'age': age,
      'gender': gender,
      'activity_level': activityLevel,
    }, timeout: const Duration(seconds: 40));
  }

  // ==========================================================
  // AI coach
  // ==========================================================

  static Future<ApiResult> chat(
    String query, {
    String? sessionId,
    String? userId,
    Map<String, dynamic>? userProfile,
  }) {
    final body = <String, dynamic>{
      'query': query,
      if (sessionId != null && sessionId.isNotEmpty) 'session_id': sessionId,
      if (userId != null && userId.isNotEmpty) 'user_id': userId,
      if (userProfile != null && userProfile.isNotEmpty)
        'user_profile': userProfile,
    };
    return _post('/api/v1/ai/chat', body, timeout: const Duration(seconds: 30));
  }

  static Future<ApiResult> clearChatSession(String sessionId) {
    return _post(
      '/api/v1/ai/chat/clear',
      {'session_id': sessionId},
      timeout: const Duration(seconds: 10),
    );
  }

  // ==========================================================
  // HTTP helpers
  // ==========================================================

  static Future<ApiResult> _get(
    String path, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    await init();
    final uri = Uri.parse('$baseUrl$path');

    debugPrint('[API] -> GET $uri');

    try {
      final response = await http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(timeout);

      debugPrint('[API] <- ${response.statusCode} $path : ${response.body}');

      dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        decoded = null;
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return ApiResult.failure(
          _detailMessage(decoded) ?? _httpMessage(response.statusCode),
          statusCode: response.statusCode,
        );
      }

      if (decoded is Map<String, dynamic>) {
        if (decoded['success'] == false) {
          return ApiResult.failure(
            _asString(decoded['message']) ?? 'Request failed.',
            error: _asString(decoded['error']),
            statusCode: response.statusCode,
          );
        }
        if (decoded['data'] != null) {
          return ApiResult(
            success: true,
            message: _asString(decoded['message']) ?? 'Done.',
            data: decoded['data'],
            statusCode: response.statusCode,
          );
        }
      }

      return ApiResult(
        success: true,
        message: 'Done.',
        data: decoded,
        statusCode: response.statusCode,
      );
    } on TimeoutException {
      debugPrint('[API] !! TIMEOUT after ${timeout.inSeconds}s on GET $path');
      return ApiResult.failure(
        'The server took too long to respond.',
        error: 'timeout',
      );
    } catch (error) {
      debugPrint('[API] !! ERROR on GET $path : $error');
      return ApiResult.failure(
        'Cannot reach the server at $baseUrl.',
        error: error.toString(),
      );
    }
  }

  static Future<ApiResult> _post(
    String path,
    Map<String, dynamic> body, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    await init();
    final uri = Uri.parse('$baseUrl$path');

    // Dev trace: makes it easy to confirm the measurements reach the model.
    debugPrint('[API] -> POST $uri');
    debugPrint('[API]    body: ${jsonEncode(body)}');

    try {
      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(timeout);

      debugPrint('[API] <- ${response.statusCode} $path : ${response.body}');

      // The user asked to see exactly what the model returned in the terminal.
      // `print` writes directly to the stdout of `flutter run`.
      if (path == '/api/v1/rec/recommend') {
        final modelLog = '[MODEL RESPONSE] ${response.body}';
        // ignore: avoid_print
        print(modelLog);
      }

      dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        decoded = null;
      }

      if (decoded is Map<String, dynamic>) {
        // Works with both response shapes:
        //  - wrapped:  {"success": true, "message": "...", "data": {...}}
        //  - raw JSON: {...} straight from a FastAPI response_model
        // A request only fails on a non-2xx status or an explicit
        // `"success": false`.
        final ok =
            response.statusCode >= 200 &&
            response.statusCode < 300 &&
            decoded['success'] != false;

        final message =
            _asString(decoded['message']) ??
            _detailMessage(decoded) ??
            (ok ? 'Done.' : _httpMessage(response.statusCode));

        return ApiResult(
          success: ok,
          message: message,
          data: decoded.containsKey('data') ? decoded['data'] : decoded,
          error: _asString(decoded['error']),
          statusCode: response.statusCode,
        );
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ApiResult(
          success: true,
          message: 'Done.',
          data: decoded,
          statusCode: response.statusCode,
        );
      }

      return ApiResult.failure(
        _httpMessage(response.statusCode),
        statusCode: response.statusCode,
      );
    } on TimeoutException {
      debugPrint('[API] !! TIMEOUT after ${timeout.inSeconds}s on POST $path');
      return ApiResult.failure(
        'The server took too long to respond. Check that the backend is running.',
        error: 'timeout',
      );
    } catch (error) {
      debugPrint('[API] !! ERROR on POST $path : $error');
      return ApiResult.failure(
        'Cannot reach the server at $baseUrl. '
        'Start the backend and make sure the phone and computer are on the same network.',
        error: error.toString(),
      );
    }
  }

  /// Reads FastAPI's `detail` field. It is a plain string for HTTPException
  /// and a list of `{loc, msg}` objects for 422 validation errors, for
  /// example `height: Field required`.
  static String? _detailMessage(dynamic decoded) {
    if (decoded is! Map<String, dynamic>) return null;
    final detail = decoded['detail'];
    if (detail is String) return _asString(detail);
    if (detail is List && detail.isNotEmpty) {
      final first = detail.first;
      if (first is Map) {
        final loc = first['loc'];
        final field = loc is List ? loc.skip(1).join('.') : '';
        final msg = _asString(first['msg']) ?? 'Invalid value';
        return field.isEmpty ? msg : '$field: $msg';
      }
      return _asString(first);
    }
    return null;
  }

  static String _httpMessage(int statusCode) {
    switch (statusCode) {
      case 401:
      case 403:
        return 'The server rejected the request. Please sign in again.';
      case 404:
        return 'The requested API endpoint was not found.';
      case 422:
        return 'The server could not accept the submitted data.';
      case 500:
        return 'The backend reported an internal error.';
      default:
        return 'Request failed (HTTP $statusCode).';
    }
  }

  static String? _asString(dynamic value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static int _readInt(dynamic value, int fallback) {
    if (value is num) return value.round();
    final parsed = int.tryParse(value?.toString().trim() ?? '');
    return parsed ?? fallback;
  }
}
