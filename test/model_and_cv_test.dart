import 'dart:convert';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fit_pro/pages/live_workout_page.dart';
import 'package:fit_pro/services/api_service.dart';
import 'package:fit_pro/services/fitness_plan.dart';

/// flutter_test installs an override that blocks all HTTP. This restores the
/// default (real) client so the local capture server sees the real payload.
class _RealHttpOverrides extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  HttpOverrides.global = _RealHttpOverrides();

  test(
    'onboarding measurements are posted to the recommendation model',
    () async {
      SharedPreferences.setMockInitialValues({});

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final requests = <Map<String, dynamic>>[];

      server.listen((request) async {
        final body = await utf8.decoder.bind(request).join();
        requests.add(jsonDecode(body) as Map<String, dynamic>);

        request.response
          ..headers.contentType = ContentType.json
          ..write(
            jsonEncode({
              'success': true,
              'data': {'ok': true},
            }),
          );
        await request.response.close();
      });

      await ApiService.setBaseUrl('http://127.0.0.1:${server.port}');

      final result = await ApiService.generateRecommendation(
        userId: '11111111-1111-1111-1111-111111111111',
        age: 26,
        gender: 'Male',
        weightKg: 75,
        heightCm: 175,
        goal: 'Build Muscle',
      );

      expect(result.success, isTrue);
      expect(requests, hasLength(1));

      final payload = requests.single;
      expect(payload['user_id'], '11111111-1111-1111-1111-111111111111');
      expect(payload['height'], 175);
      expect(payload['weight'], 75);
      expect(payload['age'], 26);
      expect(payload['sex'], 'male');
      expect(payload['goal'], 'bulking');
      expect(payload['fitness_level'], 'beginner');
      expect(payload['training_days'], 3);
      expect(payload['meals_per_day'], 4);

      await server.close();
    },
  );

  test('extra plan inputs are posted to the recommendation model', () async {
    SharedPreferences.setMockInitialValues({});

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final requests = <Map<String, dynamic>>[];

    server.listen((request) async {
      final body = await utf8.decoder.bind(request).join();
      requests.add(jsonDecode(body) as Map<String, dynamic>);

      request.response
        ..headers.contentType = ContentType.json
        ..write(
          jsonEncode({
            'success': true,
            'data': {'ok': true},
          }),
        );
      await request.response.close();
    });

    await ApiService.setBaseUrl('http://127.0.0.1:${server.port}');

    final result = await ApiService.generateRecommendation(
      userId: '11111111-1111-1111-1111-111111111111',
      age: 30,
      gender: 'Female',
      weightKg: 62,
      heightCm: 168,
      goal: 'Build Muscle',
      fitnessLevel: 'intermediate',
      trainingDays: 5,
      mealsPerDay: 6,
      minimumBudget: 40,
      maximumBudget: 120,
      currency: 'SAR',
    );

    expect(result.success, isTrue);
    expect(requests, hasLength(1));

    final payload = requests.single;
    expect(payload['fitness_level'], 'intermediate');
    expect(payload['training_days'], 5);
    expect(payload['meals_per_day'], 6);
    expect(payload['minimum_budget'], 40);
    expect(payload['maximum_budget'], 120);
    expect(payload['currency'], 'SAR');

    await server.close();
  });

  test(
    'exercise catalogue is fetched from /api/v1/live/exercises/info',
    () async {
      SharedPreferences.setMockInitialValues({});

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      String? requestedPath;
      server.listen((request) async {
        requestedPath = request.uri.path;
        request.response
          ..headers.contentType = ContentType.json
          ..write(
            jsonEncode({
              'success': true,
              'protocol': 'WebSocket',
              'websocket_url':
                  'ws://localhost:8000/api/v1/live/ws/track/{exercise_name}',
              'supported_exercises': [
                'BICEP_CURL',
                'SQUAT',
                'LUNGE',
                'PUSH_UP',
                'SUPERMAN',
                'SHOULDER_PRESS',
                'DIPS',
                'PLANK',
              ],
            }),
          );
        await request.response.close();
      });

      await ApiService.setBaseUrl('http://127.0.0.1:${server.port}');

      final result = await ApiService.fetchExercises();
      expect(result.success, isTrue);
      expect(requestedPath, '/api/v1/live/exercises/info');

      final items = FitnessPlan.parseExercises(result.data);
      expect(items.length, 8);
      expect(items.first.cvExercise, 'BICEP_CURL');
      expect(items.last.cvExercise, 'PLANK');

      await server.close();
    },
  );

  test(
    'force refresh never invents demo measurements without a profile',
    () async {
      SharedPreferences.setMockInitialValues({
        'recommendation_plan': jsonEncode({
          'assessment': {'target_calories': 111},
        }),
      });

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      var postCount = 0;
      server.listen((request) async {
        await utf8.decoder.bind(request).join();
        postCount++;
        request.response
          ..headers.contentType = ContentType.json
          ..write(
            jsonEncode({
              'success': true,
              'data': {
                'assessment': {'target_calories': 2450},
              },
            }),
          );
        await request.response.close();
      });

      await ApiService.setBaseUrl('http://127.0.0.1:${server.port}');

      final plan = await ApiService.ensurePlan(force: true);

      expect(postCount, 0);
      expect(plan?['assessment']?['target_calories'], 111);

      await server.close();
    },
  );

  test(
    'ensurePlan forwards saved model inputs from SharedPreferences',
    () async {
      SharedPreferences.setMockInitialValues({
        'auth_user_id': '11111111-1111-1111-1111-111111111111',
        'auth_access_token': 'test-jwt',
        'onboarding_profile': jsonEncode({
          'user_id': '11111111-1111-1111-1111-111111111111',
          'age': 31,
          'gender': 'Female',
          'weight_kg': 60,
          'height_cm': 165,
          'goal': 'Build Muscle',
          'fitness_level': 'advanced',
          'training_days': 5,
          'meals_per_day': 6,
          'minimum_budget': 50,
          'maximum_budget': 150,
          'currency': 'SAR',
        }),
      });

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      Map<String, dynamic>? payload;
      server.listen((request) async {
        final body = await utf8.decoder.bind(request).join();
        payload = jsonDecode(body) as Map<String, dynamic>;

        request.response
          ..headers.contentType = ContentType.json
          ..write(
            jsonEncode({
              'success': true,
              'data': {'ok': true},
            }),
          );
        await request.response.close();
      });

      await ApiService.setBaseUrl('http://127.0.0.1:${server.port}');

      await ApiService.ensurePlan();

      expect(payload, isNotNull);
      final sent = payload!;
      expect(sent['training_days'], 5);
      expect(sent['meals_per_day'], 6);
      expect(sent['fitness_level'], 'advanced');
      expect(sent['minimum_budget'], 50);
      expect(sent['maximum_budget'], 150);
      expect(sent['currency'], 'SAR');

      await server.close();
    },
  );

  test('live CV socket URL points at the tracking endpoint', () async {
    SharedPreferences.setMockInitialValues({});
    await ApiService.setBaseUrl('https://backend.example.com');

    expect(
      ApiService.liveSocketUrl,
      'wss://backend.example.com/api/v1/live/ws/track',
    );
  });

  test(
    'auto-detects a reachable backend URL when no override is configured',
    () async {
      SharedPreferences.setMockInitialValues({});

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        request.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'success': true, 'service': 'test'}));
        await request.response.close();
      });

      await ApiService.setBaseUrl('');
      await ApiService.detectBestBaseUrl(
        candidates: ['http://127.0.0.1:${server.port}'],
      );

      expect(ApiService.baseUrl, 'http://127.0.0.1:${server.port}');

      await server.close();
    },
  );

  test('CV camera picker prefers the requested lens and falls back safely', () {
    const back = CameraDescription(
      name: 'back-camera',
      lensDirection: CameraLensDirection.back,
      sensorOrientation: 90,
    );
    const front = CameraDescription(
      name: 'front-camera',
      lensDirection: CameraLensDirection.front,
      sensorOrientation: 270,
    );

    expect(
      pickCameraDescription([back, front], CameraLensDirection.front)?.name,
      'front-camera',
    );
    expect(
      pickCameraDescription([back, front], CameraLensDirection.back)?.name,
      'back-camera',
    );
    // The helper only reports an exact match. The page handles the fallback
    // to the only available lens and tells the user about it.
    expect(pickCameraDescription([back], CameraLensDirection.front), isNull);
    expect(pickCameraDescription(const [], CameraLensDirection.back), isNull);
  });

  test('CV frames are rotated upright and mirrored for the front lens', () {
    const back = CameraDescription(
      name: 'back-camera',
      lensDirection: CameraLensDirection.back,
      sensorOrientation: 90,
    );
    const front = CameraDescription(
      name: 'front-camera',
      lensDirection: CameraLensDirection.front,
      sensorOrientation: 270,
    );

    final backTransform = cvFrameTransform(back);
    expect(backTransform.rotation, 90);
    expect(backTransform.mirror, isFalse);

    final frontTransform = cvFrameTransform(front);
    expect(frontTransform.rotation, 270);
    expect(frontTransform.mirror, isTrue);

    expect(cvFrameTransform(null).rotation, 0);
    expect(cvFrameTransform(null).mirror, isFalse);
  });

  test('CV camera direction is remembered between visits', () async {
    SharedPreferences.setMockInitialValues({});

    expect(await ApiService.cachedCvCameraDirection(), isNull);

    await ApiService.saveCvCameraDirection('front');
    expect(await ApiService.cachedCvCameraDirection(), 'front');

    await ApiService.saveCvCameraDirection('back');
    expect(await ApiService.cachedCvCameraDirection(), 'back');
  });

  testWidgets('live CV screen exposes front and back camera choices', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      const MaterialApp(
        home: LiveWorkoutPage(exerciseKey: 'SQUAT', exerciseName: 'Squat'),
      ),
    );
    // The camera plugin has no real channel in widget tests, so do not wait
    // for initialization to settle; the selector is present immediately.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Back'), findsOneWidget);
    expect(find.text('Front'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('all 16 exercises are supported and parsed correctly', () {
    final list = [
      'BICEP_CURL',
      'HAMMER_CURL',
      'SQUAT',
      'WALL_SIT',
      'LUNGE',
      'GLUTE_BRIDGE',
      'PUSH_UP',
      'CHEST_FLY',
      'SUPERMAN',
      'BENT_OVER_ROW',
      'SHOULDER_PRESS',
      'LATERAL_RAISE',
      'DIPS',
      'OVERHEAD_TRICEP',
      'PLANK',
      'LEG_RAISE',
    ];
    for (final key in list) {
      expect(ExerciseItem.supportedCvKeys.contains(key), isTrue);
      expect(ExerciseItem.normaliseCvKey(key), key);
    }
  });
}
