import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Result wrapper for every call to the Forma AI backend.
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
/// Server URL precedence (highest first):
/// 1. The in-app "Server URL" setting, persisted on the device. This lets a
///    demo switch to a fresh tunnel URL without rebuilding the app.
/// 2. `--dart-define=API_BASE_URL=https://...` injected at build time
///    (GitHub Actions / local release builds).
/// 3. [productionPlaceholder] until the live backend URL is known.
///
/// There is deliberately no LAN/localhost default: a shipped build must never
/// silently point at a developer machine.
class ApiService {
  ApiService._();

  static const String productionPlaceholder =
      'https://smart-fitness-backend.example.com';

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String _envExercisesPath = String.fromEnvironment(
    'EXERCISES_PATH',
  );

  static const String _prefsBaseUrlKey = 'api_base_url';
  static const String _prefsUserIdKey = 'auth_user_id';
  static const String _prefsFullNameKey = 'auth_full_name';
  static const String _prefsEmailKey = 'auth_email';
  static const String _prefsUsernameKey = 'auth_username';
  static const String _prefsPhoneKey = 'auth_phone';
  static const String _prefsAccessTokenKey = 'auth_access_token';
  static const String _prefsRefreshTokenKey = 'auth_refresh_token';
  static const String _prefsOnboardingKey = 'onboarding_complete';
  static const String _prefsNeedsOnboardingKey = 'needs_onboarding';
  static const String _prefsPlanKey = 'recommendation_plan';
  static const String _prefsPlanOwnerKey = 'recommendation_plan_owner';
  static const String _prefsProfileKey = 'onboarding_profile';
  static const String _prefsLastCvKey = 'last_cv_result';
  static const String _prefsLastCvOwnerKey = 'last_cv_result_owner';
  static const String _prefsCvCameraKey = 'cv_camera_direction';
  static const String _prefsTrainingLocationKey = 'training_location';
  static const String _prefsWaterKey = 'water_cups';
  static const String _prefsWaterDateKey = 'water_cups_date';
  static const String _prefsChatSessionKey = 'ai_chat_session_id';

  /// Identity planted by the old forced-guest builds. It is recognised only
  /// so stale installs are migrated to a real sign-in; it is never created.
  static const String legacyGuestUserId =
      '00000000-0000-0000-0000-000000000001';

  static String? _storedBaseUrl;
  static bool _loaded = false;

  static String get baseUrl {
    final value = (_storedBaseUrl != null && _storedBaseUrl!.isNotEmpty)
        ? _storedBaseUrl!
        : (_envBaseUrl.isNotEmpty ? _envBaseUrl : productionPlaceholder);
    return _normaliseBaseUrl(value) ?? productionPlaceholder;
  }

  /// True while the app still points at the placeholder (no live URL yet).
  static bool get usingPlaceholderServer => baseUrl == productionPlaceholder;

  static String get websocketBaseUrl {
    final uri = Uri.parse(baseUrl);
    return uri
        .replace(scheme: uri.scheme == 'https' ? 'wss' : 'ws')
        .toString()
        .replaceAll(RegExp(r'/+$'), '');
  }

  static String? _normaliseBaseUrl(String? raw) {
    var value = (raw ?? '').trim();
    if (value.isEmpty) return null;
    if (!value.contains('://')) value = 'https://$value';
    value = value.replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(value);
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.scheme != 'https' && uri.scheme != 'http') return null;
    // Strip any path/query: contract paths are appended by this client.
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
    ).toString();
  }

  static Future<void> init() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _storedBaseUrl = _normaliseBaseUrl(prefs.getString(_prefsBaseUrlKey));
    _loaded = true;
    await _migrateLegacyGuest(prefs);
  }

  /// Old builds forced a guest identity at every launch. Clear that planted
  /// identity (and its caches) once so the user signs in for real.
  static Future<void> _migrateLegacyGuest(SharedPreferences prefs) async {
    final id = prefs.getString(_prefsUserIdKey);
    final token = prefs.getString(_prefsAccessTokenKey);
    if ((id == legacyGuestUserId || id == 'guest-demo') &&
        (token == null || token.isEmpty)) {
      await _clearPersonalData(prefs, keepServerUrl: true);
    }
  }

  /// Probes the configured server once, without blocking first frame and
  /// without guessing LAN addresses. [candidates] exists for tests/tools.
  static Future<bool> detectBestBaseUrl({List<String>? candidates}) async {
    await init();
    final options = <String>[];
    void add(String? value) {
      final clean = _normaliseBaseUrl(value);
      if (clean != null && !options.contains(clean)) options.add(clean);
    }

    if (candidates != null) {
      for (final candidate in candidates) {
        add(candidate);
      }
    } else {
      add(baseUrl);
    }

    for (final candidate in options) {
      try {
        final response = await http
            .get(
              Uri.parse('$candidate/health'),
              headers: {'Accept': 'application/json'},
            )
            .timeout(const Duration(seconds: 4));
        if (response.statusCode >= 200 && response.statusCode < 300) {
          if (candidates != null) {
            // Explicit probe list (tests): remember the reachable one.
            _storedBaseUrl = candidate;
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(_prefsBaseUrlKey, candidate);
          }
          debugPrint('[API] server reachable: $candidate');
          return true;
        }
      } catch (_) {
        // Keep the configured URL; the UI surfaces connection errors.
      }
    }
    debugPrint('[API] server not reachable yet: $baseUrl');
    return false;
  }

  static Future<void> setBaseUrl(String value) async {
    await init();
    _storedBaseUrl = _normaliseBaseUrl(value);
    final prefs = await SharedPreferences.getInstance();
    if (_storedBaseUrl == null) {
      await prefs.remove(_prefsBaseUrlKey);
    } else {
      await prefs.setString(_prefsBaseUrlKey, _storedBaseUrl!);
    }
  }

  static Future<bool> testConnection() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 8));
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// In-app Server URL setting (splash, login, profile, AI coach).
  static Future<void> showServerSettingsDialog(BuildContext context) async {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final controller = TextEditingController(text: baseUrl);

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(isArabic ? 'رابط السيرفر' : 'Server URL'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isArabic
                    ? 'الصق رابط الباك إند العام (HTTPS). بيتحفظ على الجهاز وبيتقدّم على رابط البناء، فتقدر تغيّره يوم العرض من غير إعادة بناء.'
                    : 'Paste the public backend URL (HTTPS). It is saved on this device and takes precedence over the build-time URL, so it can change on demo day without a rebuild.',
                style: const TextStyle(fontSize: 12.5, height: 1.4),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'API base URL',
                  hintText: 'https://your-backend.example.com',
                ),
              ),
              if (usingPlaceholderServer) ...[
                const SizedBox(height: 10),
                Text(
                  isArabic
                      ? 'لسه على الرابط المؤقت — حط الرابط الحي قبل تسجيل الدخول.'
                      : 'Still on the placeholder URL — set the live URL before signing in.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFFFA21A),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, ''),
              child: Text(isArabic ? 'إعادة تعيين' : 'Reset'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(isArabic ? 'إلغاء' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text),
              child: Text(isArabic ? 'حفظ' : 'Save'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (result == null) return;

    await setBaseUrl(result);
    if (!context.mounted) return;
    final connected = await testConnection();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          connected
              ? (isArabic ? 'متصل بـ $baseUrl' : 'Connected to $baseUrl')
              : (isArabic
                    ? 'اتحفظ $baseUrl بس السيرفر مردّش.'
                    : 'Saved $baseUrl but the server did not respond.'),
        ),
        backgroundColor: connected
            ? const Color(0xFF1B5E20)
            : const Color(0xFFB00020),
      ),
    );
  }

  // ==========================================================
  // WebSocket
  // ==========================================================

  static String get liveSocketUrl => '$websocketBaseUrl/api/v1/live/ws/track';

  /// `wss://host/api/v1/live/ws/track/{exercise}?user_id=...&lang=ar|en`
  static String liveSocketUrlFor(
    String exercise, {
    String lang = 'en',
    String? userId,
  }) {
    final queryParams = <String, String>{
      if (userId != null && userId.trim().isNotEmpty) 'user_id': userId.trim(),
      'lang': lang == 'ar' ? 'ar' : 'en',
      // compact=2: body-only landmark arrays [index, x, y], no
      // connections (defined locally). Parser still accepts compact=1.
      'compact': '2',
    };
    final baseUri = Uri.parse(
      '$liveSocketUrl/${Uri.encodeComponent(exercise)}',
    );
    return baseUri.replace(queryParameters: queryParams).toString();
  }

  // ==========================================================
  // Session storage
  // ==========================================================

  /// Saves a signup/login payload. A different user (or the old guest)
  /// never inherits the previous person's profile/plan/CV/location caches.
  static Future<void> saveSession(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    final flat = _flattenAuthPayload(data);
    final newUserId = _asString(flat['user_id'] ?? flat['id']);
    final previousUserId = prefs.getString(_prefsUserIdKey);

    if (newUserId != null &&
        previousUserId != null &&
        previousUserId != newUserId) {
      await _clearPersonalCaches(prefs);
    }
    if (previousUserId == legacyGuestUserId && newUserId != legacyGuestUserId) {
      await _clearPersonalCaches(prefs);
    }

    final sameUser = newUserId != null && newUserId == previousUserId;
    Future<void> write(
      String key,
      dynamic value, {
      bool keepIfAbsentForSameUser = false,
    }) async {
      final text = _asString(value);
      if (text == null) {
        if (!(keepIfAbsentForSameUser && sameUser)) {
          await prefs.remove(key);
        }
      } else {
        await prefs.setString(key, text);
      }
    }

    await write(_prefsUserIdKey, newUserId);
    await write(
      _prefsFullNameKey,
      flat['full_name'] ?? flat['name'],
      keepIfAbsentForSameUser: true,
    );
    await write(_prefsEmailKey, flat['email'], keepIfAbsentForSameUser: true);
    await write(
      _prefsUsernameKey,
      flat['username'],
      keepIfAbsentForSameUser: true,
    );
    await write(_prefsPhoneKey, flat['phone'], keepIfAbsentForSameUser: true);
    await write(_prefsAccessTokenKey, flat['access_token']);
    await write(_prefsRefreshTokenKey, flat['refresh_token']);

    final needsOnboarding = flat['needs_onboarding'];
    if (needsOnboarding is bool) {
      await prefs.setBool(_prefsNeedsOnboardingKey, needsOnboarding);
      await prefs.setBool(_prefsOnboardingKey, !needsOnboarding);
    }
  }

  static Map<String, dynamic> _flattenAuthPayload(Map<String, dynamic> data) {
    final flat = Map<String, dynamic>.from(data);
    for (final key in const ['user', 'session', 'profile']) {
      final nested = data[key];
      if (nested is Map) {
        for (final entry in nested.entries) {
          flat.putIfAbsent(entry.key.toString(), () => entry.value);
        }
        if (key == 'user' && nested['id'] != null) {
          flat.putIfAbsent('user_id', () => nested['id']);
        }
        final meta = nested['user_metadata'];
        if (meta is Map && meta['full_name'] != null) {
          flat.putIfAbsent('full_name', () => meta['full_name']);
        }
      }
    }
    return flat;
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
    final id = prefs.getString(_prefsUserIdKey);
    return (id == null || id.isEmpty || id == legacyGuestUserId) ? null : id;
  }

  static Future<String?> fullName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefsFullNameKey);
  }

  static Future<void> saveFullName(String name) async {
    if (name.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsFullNameKey, name.trim());
  }

  static Future<String?> accessToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_prefsAccessTokenKey);
    return (token == null || token.isEmpty) ? null : token;
  }

  /// A real signed-in session: a non-guest user id plus a JWT.
  static Future<bool> hasRealSession() async {
    return await userId() != null && await accessToken() != null;
  }

  static Future<bool> needsOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    final flag = prefs.getBool(_prefsNeedsOnboardingKey);
    if (flag != null) return flag;
    return !(prefs.getBool(_prefsOnboardingKey) ?? false);
  }

  static Future<void> markOnboardingComplete() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsOnboardingKey, true);
    await prefs.setBool(_prefsNeedsOnboardingKey, false);
  }

  static Future<bool> isOnboardingComplete() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefsOnboardingKey) ?? false;
  }

  /// Logout: session, profile, plan, location, CV, water and chat state all
  /// go. The Server URL and camera-lens preference are device settings and
  /// intentionally survive.
  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await _clearPersonalData(prefs, keepServerUrl: true);
  }

  static Future<void> _clearPersonalData(
    SharedPreferences prefs, {
    required bool keepServerUrl,
  }) async {
    for (final key in const [
      _prefsUserIdKey,
      _prefsFullNameKey,
      _prefsEmailKey,
      _prefsUsernameKey,
      _prefsPhoneKey,
      _prefsAccessTokenKey,
      _prefsRefreshTokenKey,
      _prefsOnboardingKey,
      _prefsNeedsOnboardingKey,
    ]) {
      await prefs.remove(key);
    }
    await _clearPersonalCaches(prefs);
    if (!keepServerUrl) {
      await prefs.remove(_prefsBaseUrlKey);
      _storedBaseUrl = null;
    }
  }

  static Future<void> _clearPersonalCaches(SharedPreferences prefs) async {
    for (final key in const [
      _prefsPlanKey,
      _prefsPlanOwnerKey,
      _prefsProfileKey,
      _prefsLastCvKey,
      _prefsLastCvOwnerKey,
      _prefsTrainingLocationKey,
      _prefsWaterKey,
      _prefsWaterDateKey,
      _prefsChatSessionKey,
    ]) {
      await prefs.remove(key);
    }
  }

  // ==========================================================
  // Profile / plan / location caches (owner-bound)
  // ==========================================================

  static Future<void> saveProfile(Map<String, dynamic> profile) async {
    final prefs = await SharedPreferences.getInstance();
    final owner = await userId();
    final bound = Map<String, dynamic>.from(profile);
    if (owner != null) bound['user_id'] = owner;
    await prefs.setString(_prefsProfileKey, jsonEncode(bound));
    final location = _asString(bound['training_location'])?.toLowerCase();
    if (location == 'home' || location == 'gym') {
      await prefs.setString(_prefsTrainingLocationKey, location!);
    }
    final name = _asString(bound['full_name']);
    if (name != null) await prefs.setString(_prefsFullNameKey, name);
  }

  static Future<Map<String, dynamic>?> cachedProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsProfileKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final owner = await userId();
      final profileOwner = _asString(decoded['user_id'] ?? decoded['id']);
      if (owner != null && profileOwner != null && profileOwner != owner) {
        await _clearPersonalCaches(prefs);
        return null;
      }
      if (profileOwner == legacyGuestUserId) {
        await _clearPersonalCaches(prefs);
        return null;
      }
      return decoded;
    } catch (_) {
      return null;
    }
  }

  static Future<void> savePlan(Map<String, dynamic> plan) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsPlanKey, jsonEncode(plan));
    final owner = await userId();
    if (owner == null) {
      await prefs.remove(_prefsPlanOwnerKey);
    } else {
      await prefs.setString(_prefsPlanOwnerKey, owner);
    }
  }

  static Future<Map<String, dynamic>?> cachedPlan() async {
    final prefs = await SharedPreferences.getInstance();
    final owner = await userId();
    final planOwner = prefs.getString(_prefsPlanOwnerKey);
    if (owner != null && planOwner != null && planOwner != owner) {
      await prefs.remove(_prefsPlanKey);
      await prefs.remove(_prefsPlanOwnerKey);
      return null;
    }
    final raw = prefs.getString(_prefsPlanKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  /// Home/Gym choice: persisted, changeable, cleared on logout.
  static Future<String> cachedTrainingLocation() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_prefsTrainingLocationKey)?.toLowerCase();
    if (stored == 'home' || stored == 'gym') return stored!;
    final profile = await cachedProfile();
    final raw = (_asString(profile?['training_location']) ?? '').toLowerCase();
    if (raw == 'home' || raw == 'gym') return raw;
    final plan = await cachedPlan();
    final planRaw = (_asString(plan?['training_location']) ?? '').toLowerCase();
    return planRaw == 'home' ? 'home' : 'gym';
  }

  static Future<void> saveTrainingLocation(String location) async {
    final safe = location.toLowerCase() == 'home' ? 'home' : 'gym';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsTrainingLocationKey, safe);
    final profile = await cachedProfile();
    if (profile != null) {
      profile['training_location'] = safe;
      await saveProfile(profile);
    }
  }

  static Future<void> saveLastCvResult(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsLastCvKey, jsonEncode(data));
    final owner = await userId();
    if (owner == null) {
      await prefs.remove(_prefsLastCvOwnerKey);
    } else {
      await prefs.setString(_prefsLastCvOwnerKey, owner);
    }
  }

  static Future<Map<String, dynamic>?> lastCvResult() async {
    final prefs = await SharedPreferences.getInstance();
    final owner = await userId();
    final cvOwner = prefs.getString(_prefsLastCvOwnerKey);
    if (owner != null && cvOwner != null && cvOwner != owner) {
      await prefs.remove(_prefsLastCvKey);
      await prefs.remove(_prefsLastCvOwnerKey);
      return null;
    }
    final raw = prefs.getString(_prefsLastCvKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveCvCameraDirection(String direction) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsCvCameraKey, direction);
  }

  static Future<String?> cachedCvCameraDirection() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefsCvCameraKey);
  }

  /// Water intake is a real per-day counter the user taps; it starts at 0.
  static Future<int> waterCupsToday() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_prefsWaterDateKey) != _todayKey()) return 0;
    return prefs.getInt(_prefsWaterKey) ?? 0;
  }

  static Future<void> saveWaterCupsToday(int cups) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsWaterKey, cups.clamp(0, 8).toInt());
    await prefs.setString(_prefsWaterDateKey, _todayKey());
  }

  static String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  static Future<String?> chatSessionId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefsChatSessionKey);
  }

  static Future<void> saveChatSessionId(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null || id.isEmpty) {
      await prefs.remove(_prefsChatSessionKey);
    } else {
      await prefs.setString(_prefsChatSessionKey, id);
    }
  }

  // ==========================================================
  // Authentication + profile
  // ==========================================================

  static Future<ApiResult> signup({
    required String username,
    required String email,
    required String phone,
    required String password,
  }) {
    return _post(
      '/api/v1/auth/signup',
      {
        'full_name': username,
        'username': username,
        'email': email,
        'phone': phone,
        'password': password,
      },
      timeout: const Duration(seconds: 30),
      authenticated: false,
    );
  }

  static Future<ApiResult> login({
    required String email,
    required String password,
  }) {
    return _post(
      '/api/v1/auth/login',
      {'email': email, 'password': password},
      timeout: const Duration(seconds: 30),
      authenticated: false,
    );
  }

  /// `GET /api/v1/auth/profile/{user_id}` with the JWT. On success the
  /// normalised profile is cached (bound to this user) and onboarding state
  /// is derived from whether real measurements exist.
  static Future<ApiResult> fetchProfile(String userId) async {
    final result = await _get(
      '/api/v1/auth/profile/${Uri.encodeComponent(userId)}',
      timeout: const Duration(seconds: 20),
    );
    if (result.success && result.data is Map) {
      final profile = normaliseProfile(
        Map<String, dynamic>.from(result.data as Map),
        userId: userId,
      );
      final previous = await cachedProfile();
      // Keep local-only extras (meals/budget/level) for the same user.
      final merged = <String, dynamic>{...?previous, ...profile};
      await saveProfile(merged);
      if (profileHasMeasurements(merged)) {
        await markOnboardingComplete();
      }
      return ApiResult(
        success: true,
        message: result.message,
        data: merged,
        statusCode: result.statusCode,
      );
    }
    return result;
  }

  static bool profileHasMeasurements(Map<String, dynamic> profile) {
    return _readNum(profile['age']) != null &&
        _readNum(profile['weight_kg']) != null &&
        _readNum(profile['height_cm']) != null;
  }

  /// Maps backend profile shapes onto the keys the UI/onboarding use.
  static Map<String, dynamic> normaliseProfile(
    Map<String, dynamic> raw, {
    String? userId,
  }) {
    final source = raw['profile'] is Map
        ? Map<String, dynamic>.from(raw['profile'] as Map)
        : raw;
    String? text(List<String> keys) {
      for (final key in keys) {
        final value = _asString(source[key]);
        if (value != null) return value;
      }
      return null;
    }

    num? number(List<String> keys) {
      for (final key in keys) {
        final value = _readNum(source[key]);
        if (value != null) return value;
      }
      return null;
    }

    final location = (text(const ['training_location', 'location']) ?? '')
        .toLowerCase();
    final genderRaw = (text(const ['gender', 'sex']) ?? '').toLowerCase();
    return <String, dynamic>{
      'user_id': text(const ['user_id', 'id', 'profile_id']) ?? userId,
      if (text(const ['full_name', 'name']) != null)
        'full_name': text(const ['full_name', 'name']),
      if (text(const ['email']) != null) 'email': text(const ['email']),
      if (number(const ['age']) != null) 'age': number(const ['age'])!.round(),
      if (genderRaw.isNotEmpty)
        'gender': genderRaw.startsWith('f') ? 'Female' : 'Male',
      if (number(const ['weight_kg', 'weight']) != null)
        'weight_kg': number(const ['weight_kg', 'weight'])!.toDouble(),
      if (number(const ['height_cm', 'height']) != null)
        'height_cm': number(const ['height_cm', 'height'])!.toDouble(),
      if (text(const ['goal', 'fitness_goal']) != null)
        'goal': text(const ['goal', 'fitness_goal']),
      if (text(const ['activity_level']) != null)
        'activity_level': text(const ['activity_level']),
      if (location == 'home' || location == 'gym')
        'training_location': location,
      if (number(const ['training_days']) != null)
        'training_days': number(const ['training_days'])!.round(),
      if (number(const ['meals_per_day']) != null)
        'meals_per_day': number(const ['meals_per_day'])!.round(),
      if (text(const ['fitness_level']) != null)
        'fitness_level': text(const ['fitness_level']),
    };
  }

  static Future<ApiResult> completeOnboarding({
    required String userId,
    required String fullName,
    required int age,
    required String gender,
    required double weightKg,
    required double heightCm,
    required String goal,
    String activityLevel = 'active',
    String trainingLocation = 'gym',
    int trainingDays = 4,
  }) async {
    final safeLocation = trainingLocation.toLowerCase() == 'home'
        ? 'home'
        : 'gym';
    final safeDays = trainingDays
        .clamp(2, safeLocation == 'home' ? 6 : 5)
        .toInt();
    final result = await _post('/api/v1/auth/onboarding', {
      'user_id': userId,
      'full_name': fullName,
      'age': age,
      'gender': gender,
      'weight_kg': weightKg,
      'height_cm': heightCm,
      'activity_level': activityLevel,
      'fitness_goal': goal,
      'medical_conditions': <String>[],
      'equipment_available': safeLocation == 'home'
          ? <String>['None']
          : <String>['Gym'],
      'training_location': safeLocation,
      'training_days': safeDays,
    }, timeout: const Duration(seconds: 40));
    if (result.success) {
      await saveTrainingLocation(safeLocation);
      await markOnboardingComplete();
    }
    return result;
  }

  // ==========================================================
  // Plan generation
  // ==========================================================

  /// Returns the cached plan, or regenerates it from the signed-in user's
  /// saved answers. Never invents demo measurements.
  static Future<Map<String, dynamic>?> ensurePlan({bool force = false}) async {
    final cached = await cachedPlan();
    if (cached != null && !force) return cached;

    final profile = await cachedProfile();
    final currentUserId = await userId();
    if (profile == null || currentUserId == null) {
      return force ? cached : null;
    }
    if (!profileHasMeasurements(profile)) return force ? cached : null;

    final trainingLocation = await cachedTrainingLocation();
    final maxDays = trainingLocation == 'home' ? 6 : 5;
    final result = await generateRecommendation(
      userId: currentUserId,
      age: _readInt(profile['age'], 0),
      gender: profile['gender']?.toString() ?? 'Male',
      weightKg: _readNum(profile['weight_kg'])!.toDouble(),
      heightCm: _readNum(profile['height_cm'])!.toDouble(),
      goal: profile['goal']?.toString() ?? 'Build Muscle',
      fitnessLevel: _asString(profile['fitness_level']) ?? 'beginner',
      trainingDays: _readInt(
        profile['training_days'],
        3,
      ).clamp(2, maxDays).toInt(),
      trainingLocation: trainingLocation,
      mealsPerDay: _readInt(profile['meals_per_day'], 4).clamp(3, 6).toInt(),
      minimumBudget: _readInt(profile['minimum_budget'], 0),
      maximumBudget: _readInt(profile['maximum_budget'], 200),
      currency: _asString(profile['currency']) ?? 'EGP',
    );

    if (result.success && result.data is Map) {
      final plan = Map<String, dynamic>.from(result.data as Map);
      await savePlan(plan);
      return plan;
    }
    return force ? cached : null;
  }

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
    final running = _recommendInFlight;
    if (running != null) return running;

    final safeLocation = trainingLocation.toLowerCase() == 'home'
        ? 'home'
        : 'gym';
    final safeDays = trainingDays
        .clamp(2, safeLocation == 'home' ? 6 : 5)
        .toInt();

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
    if (result.success && result.data is Map) {
      try {
        await savePlan(Map<String, dynamic>.from(result.data as Map));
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
  // Exercises catalogue
  // ==========================================================

  /// The 16 CV exercises + tutorial videos.
  ///
  /// Contract first: `GET /api/v1/live/exercises/info`, then the older
  /// `/api/v1/live/info` and `/api/v1/live/exercises` shapes. The caller
  /// falls back to the verified bundled catalogue when all fail.
  static Future<ApiResult> fetchExercises() async {
    await init();
    final candidates = <String>[
      if (_envExercisesPath.isNotEmpty) _envExercisesPath,
      '/api/v1/live/exercises/info',
      '/api/v1/live/info',
      '/api/v1/live/exercises',
    ];

    for (final path in candidates) {
      final result = await _get(
        path,
        timeout: const Duration(seconds: 8),
        authenticated: false,
      );
      if (!result.success) continue;

      final data = result.data;
      dynamic exercises = data;
      Map<String, dynamic> videoMap = const {};
      if (data is Map<String, dynamic>) {
        exercises =
            data['supported_exercises'] ??
            data['exercises'] ??
            data['items'] ??
            data['data'];
        final rawVideos = data['video_urls'] ?? data['videos'];
        if (rawVideos is Map) {
          videoMap = Map<String, dynamic>.from(rawVideos);
        }
      }

      if (exercises is List && exercises.isNotEmpty) {
        final enriched = exercises
            .map((item) {
              if (videoMap.isEmpty) return item;
              String? key;
              if (item is String) key = item;
              if (item is Map) {
                key = (item['key'] ?? item['cv_key'] ?? item['name'])
                    ?.toString();
              }
              if (key == null) return item;
              final videoUrl =
                  (videoMap[key] ??
                          videoMap[key.toLowerCase()] ??
                          videoMap[key.toUpperCase()])
                      ?.toString();
              if (videoUrl == null || videoUrl.isEmpty) return item;
              if (item is String) {
                return <String, dynamic>{
                  'key': item,
                  'name': item,
                  'video_url': videoUrl,
                };
              }
              final map = Map<String, dynamic>.from(item as Map);
              map.putIfAbsent('video_url', () => videoUrl);
              return map;
            })
            .toList(growable: false);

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

  static Future<ApiResult> fetchHomeExercises() async {
    await init();
    final result = await _get(
      '/api/v1/rec/home/exercises',
      timeout: const Duration(seconds: 8),
    );
    if (result.success &&
        result.data is List &&
        (result.data as List).isNotEmpty) {
      return result;
    }
    return ApiResult.failure(
      result.message.isEmpty
          ? 'Failed to load home exercises.'
          : result.message,
      error: result.error,
      statusCode: result.statusCode,
    );
  }

  // ==========================================================
  // Post-workout report, feedback/adaptation, food swaps
  // ==========================================================

  /// Persist a finished session (Home Vision or Gym) via the backend.
  static Future<ApiResult> logWorkout({
    required String workoutId,
    required int completedSets,
    required int completedReps,
    required String notes,
    int? durationMinutes,
  }) async {
    final uid = await userId();
    return _post('/api/v1/workouts/log', {
      'workout_id': workoutId,
      'completed_sets': completedSets.clamp(1, 100),
      'completed_reps': completedReps.clamp(1, 5000),
      'notes': notes,
      if (uid != null && uid.isNotEmpty) 'user_id': uid,
      if (durationMinutes != null && durationMinutes > 0)
        'duration_minutes': durationMinutes.clamp(1, 1440),
    }, timeout: const Duration(seconds: 20));
  }

  /// Gym feedback -> adaptive action + safety status from the backend.
  static Future<ApiResult> submitWorkoutFeedback({
    required int exerciseId,
    required String bodyRegion,
    required double weightLifted,
    required int repsDone,
    required int setsDone,
    required double rpe,
    required String difficulty,
    required bool painDiscomfort,
    required bool likedExercise,
    required bool completed,
  }) async {
    final uid = await userId();
    return _post('/api/v1/rec/feedback/workout', {
      'user_id': uid ?? '',
      'exercise_id': exerciseId,
      'body_region': bodyRegion == 'lower' ? 'lower' : 'upper',
      'weight_lifted': weightLifted,
      'reps_done': repsDone,
      'sets_done': setsDone,
      'rpe': rpe,
      'difficulty': difficulty,
      'pain_discomfort': painDiscomfort,
      'liked_exercise': likedExercise,
      'completed': completed,
    }, timeout: const Duration(seconds: 20));
  }

  /// ML progression prediction for the next session (backend model).
  static Future<ApiResult> predictProgression(Map<String, dynamic> payload) {
    return _post(
      '/api/v1/rec/ml/predict',
      payload,
      timeout: const Duration(seconds: 20),
    );
  }

  /// Smart food-swap candidates for one food in the nutrition plan.
  static Future<ApiResult> findFoodReplacements({
    required int foodId,
    double? quantityG,
    String? mealName,
  }) async {
    final uid = await userId();
    return _post('/api/v1/rec/nutrition/replace', {
      'user_id': uid ?? '',
      'food_id': foodId,
      if (quantityG != null && quantityG > 0) 'quantity_g': quantityG,
      if (mealName != null && mealName.isNotEmpty) 'meal_name': mealName,
      'limit': 5,
    }, timeout: const Duration(seconds: 20));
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
    return _post('/api/v1/ai/chat/clear', {
      'session_id': sessionId,
    }, timeout: const Duration(seconds: 10));
  }

  // ==========================================================
  // HTTP helpers (JWT on personal requests)
  // ==========================================================

  static Future<Map<String, String>> _headers({
    required bool authenticated,
    bool json = false,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
    };
    if (authenticated) {
      final token = await accessToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  static Future<ApiResult> _get(
    String path, {
    Duration timeout = const Duration(seconds: 20),
    bool authenticated = true,
  }) async {
    await init();
    final uri = Uri.parse('$baseUrl$path');
    debugPrint('[API] -> GET $path');
    try {
      final response = await http
          .get(uri, headers: await _headers(authenticated: authenticated))
          .timeout(timeout);
      debugPrint('[API] <- ${response.statusCode} GET $path');
      return _decode(response);
    } on TimeoutException {
      return ApiResult.failure(
        'The server took too long to respond.',
        error: 'timeout',
      );
    } catch (error) {
      debugPrint('[API] !! ERROR on GET $path: $error');
      return ApiResult.failure(
        usingPlaceholderServer
            ? 'No live server URL is configured yet. Set it from Server URL settings.'
            : 'Cannot reach the server at $baseUrl.',
        error: error.toString(),
      );
    }
  }

  static Future<ApiResult> _post(
    String path,
    Map<String, dynamic> body, {
    Duration timeout = const Duration(seconds: 20),
    bool authenticated = true,
  }) async {
    await init();
    final uri = Uri.parse('$baseUrl$path');
    debugPrint('[API] -> POST $path');
    try {
      final response = await http
          .post(
            uri,
            headers: await _headers(authenticated: authenticated, json: true),
            body: jsonEncode(body),
          )
          .timeout(timeout);
      debugPrint('[API] <- ${response.statusCode} POST $path');
      return _decode(response);
    } on TimeoutException {
      return ApiResult.failure(
        'The server took too long to respond. Check that the backend is running.',
        error: 'timeout',
      );
    } catch (error) {
      debugPrint('[API] !! ERROR on POST $path: $error');
      return ApiResult.failure(
        usingPlaceholderServer
            ? 'No live server URL is configured yet. Set it from Server URL settings.'
            : 'Cannot reach the server at $baseUrl.',
        error: error.toString(),
      );
    }
  }

  static ApiResult _decode(http.Response response) {
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }

    if (decoded is Map<String, dynamic>) {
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
  }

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

  static num? _readNum(dynamic value) {
    if (value is num) return value;
    return num.tryParse(value?.toString().trim() ?? '');
  }

  static int _readInt(dynamic value, int fallback) {
    final number = _readNum(value);
    return number?.round() ?? fallback;
  }
}
