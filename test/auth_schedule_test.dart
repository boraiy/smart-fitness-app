import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fit_pro/services/api_service.dart';
import 'package:fit_pro/services/fitness_plan.dart';

class _RealHttpOverrides extends HttpOverrides {}

const _userA = '11111111-1111-1111-1111-111111111111';
const _userB = '22222222-2222-2222-2222-222222222222';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = _RealHttpOverrides();

  test(
    'default server URL is the HTTPS placeholder, never LAN/localhost',
    () async {
      SharedPreferences.setMockInitialValues({});
      await ApiService.setBaseUrl('');
      expect(ApiService.baseUrl, ApiService.productionPlaceholder);
      expect(ApiService.baseUrl, startsWith('https://'));
      expect(ApiService.usingPlaceholderServer, isTrue);
    },
  );

  test('in-app Server URL overrides and normalises', () async {
    SharedPreferences.setMockInitialValues({});
    await ApiService.setBaseUrl('https://demo.trycloudflare.com/');
    expect(ApiService.baseUrl, 'https://demo.trycloudflare.com');
    expect(
      ApiService.liveSocketUrlFor('SQUAT', userId: _userA, lang: 'ar'),
      'wss://demo.trycloudflare.com/api/v1/live/ws/track/SQUAT'
      '?user_id=$_userA&lang=ar&compact=2',
    );
    await ApiService.setBaseUrl('');
  });

  test(
    'sign-in fetches profile with JWT and caches it for that user',
    () async {
      SharedPreferences.setMockInitialValues({});
      String? authHeader;
      String? path;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        authHeader = request.headers.value('authorization');
        path = request.uri.path;
        request.response
          ..headers.contentType = ContentType.json
          ..write(
            jsonEncode({
              'success': true,
              'message': 'Profile retrieved.',
              'data': {
                'id': _userA,
                'full_name': 'Test Athlete',
                'age': 26,
                'gender': 'male',
                'weight_kg': 80,
                'height_cm': 178,
                'fitness_goal': 'bulking',
                'training_location': 'home',
                'training_days': 4,
              },
            }),
          );
        await request.response.close();
      });

      await ApiService.setBaseUrl('http://127.0.0.1:${server.port}');
      await ApiService.saveSession({
        'user_id': _userA,
        'full_name': 'Test Athlete',
        'access_token': 'jwt-a',
        'needs_onboarding': false,
      });
      final result = await ApiService.fetchProfile(_userA);

      expect(result.success, isTrue);
      expect(path, '/api/v1/auth/profile/$_userA');
      expect(authHeader, startsWith('Bearer '));
      final cached = await ApiService.cachedProfile();
      expect(cached?['user_id'], _userA);
      expect(cached?['training_location'], 'home');
      expect(await ApiService.cachedTrainingLocation(), 'home');
      expect(await ApiService.isOnboardingComplete(), isTrue);
      await server.close();
    },
  );

  test('logout clears session, profile, plan, location and CV', () async {
    SharedPreferences.setMockInitialValues({});
    await ApiService.saveSession({
      'user_id': _userA,
      'full_name': 'Test Athlete',
      'access_token': 'jwt-a',
    });
    await ApiService.saveProfile({
      'user_id': _userA,
      'age': 26,
      'weight_kg': 80,
      'height_cm': 178,
      'training_location': 'home',
    });
    await ApiService.savePlan({
      'assessment': {'target_calories': 2400},
    });
    await ApiService.saveLastCvResult({'exercise': 'SQUAT', 'reps': 9});
    await ApiService.saveWaterCupsToday(5);
    await ApiService.saveChatSessionId('chat-1');
    await ApiService.markOnboardingComplete();

    await ApiService.clearSession();

    expect(await ApiService.hasRealSession(), isFalse);
    expect(await ApiService.userId(), isNull);
    expect(await ApiService.cachedProfile(), isNull);
    expect(await ApiService.cachedPlan(), isNull);
    expect(await ApiService.lastCvResult(), isNull);
    expect(await ApiService.waterCupsToday(), 0);
    expect(await ApiService.chatSessionId(), isNull);
    expect(await ApiService.isOnboardingComplete(), isFalse);
  });

  test('a different user never inherits the previous profile', () async {
    SharedPreferences.setMockInitialValues({});
    await ApiService.saveSession({
      'user_id': _userA,
      'full_name': 'User A',
      'access_token': 'jwt-a',
    });
    await ApiService.saveProfile({
      'user_id': _userA,
      'age': 26,
      'weight_kg': 80,
      'height_cm': 178,
      'training_location': 'home',
    });
    await ApiService.saveSession({
      'user_id': _userB,
      'access_token': 'jwt-b',
      'needs_onboarding': true,
    });
    expect(await ApiService.cachedProfile(), isNull);
    expect(await ApiService.fullName(), isNull);
    expect(await ApiService.needsOnboarding(), isTrue);
  });

  test('gym schedule places sessions on real weekdays with rest days', () {
    Map<String, dynamic> day(String name) => {
      'day_name': name,
      'exercises': [
        {'exercise_name': 'Bench Press', 'sets': 4, 'reps': '8'},
      ],
    };
    final plan = FitnessPlan.fromMap(
      {
        'workout': {
          'training_days': 3,
          'days': [day('Push'), day('Pull'), day('Legs')],
        },
      },
      now: DateTime(2026, 12, 25), // Friday
    );
    expect(plan.days.map((d) => d.weekday), [6, 1, 3]); // Sat, Mon, Wed
    expect(plan.isRestDay, isTrue); // Friday
    expect(plan.nextSession?.weekday, 6); // Saturday
    expect(plan.exercises.length, 1); // next session shown, labelled rest

    final saturday = FitnessPlan.fromMap(
      {
        'workout': {
          'training_days': 3,
          'days': [day('Push'), day('Pull'), day('Legs')],
        },
      },
      now: DateTime(2026, 12, 26), // Saturday
    );
    expect(saturday.isRestDay, isFalse);
    expect(saturday.todaySession?.name, 'Push');
    // Gym equipment work is not mapped to a CV exercise.
    expect(saturday.exercises.first.cvExercise, '');
  });

  test('bundled catalogue is exactly 16 with videos; unknown gets none', () {
    final catalog = FitnessPlan.bundledCatalog;
    expect(catalog.length, 16);
    expect(catalog.map((e) => e.cvExercise).toSet().length, 16);
    for (final item in catalog) {
      expect(item.videoUrl, startsWith('https://www.youtube.com/watch?v='));
    }
    expect(ExerciseItem.resolveVideoUrl('Mystery Movement', ''), '');
    expect(ExerciseItem.inferCvKey('Leg Press'), isNull);
    expect(ExerciseItem.inferCvKey('Bench Press'), isNull);
    expect(ExerciseItem.inferCvKey('Push Up'), 'PUSH_UP');
  });

  test('backend catalogue merges to 16, backend video wins', () {
    final merged = FitnessPlan.mergeWithBundledCatalog([
      const ExerciseItem(
        name: 'Squat',
        arabicName: 'سكوات',
        sets: '3 sets',
        arabicSets: '٣ مجموعات',
        cvExercise: 'SQUAT',
        videoUrl: 'https://www.youtube.com/watch?v=AAAAAAAAAAA',
      ),
    ]);
    expect(merged.length, 16);
    expect(
      merged.firstWhere((e) => e.cvExercise == 'SQUAT').videoUrl,
      contains('AAAAAAAAAAA'),
    );
  });

  test('plan parser invents no numbers when the backend sends none', () {
    final plan = FitnessPlan.fromMap(const {});
    expect(plan.caloriesTarget, 0);
    expect(plan.proteinG, 0);
    expect(plan.workoutMinutes, 0);
    expect(plan.workoutCalories, 0);
    expect(plan.exercises, isEmpty);
  });
}
