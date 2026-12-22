import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fit_pro/pages/post_workout_report_page.dart';
import 'package:fit_pro/services/api_service.dart';
import 'package:fit_pro/services/fitness_plan.dart';

class _RealHttpOverrides extends HttpOverrides {}

const _user = '33333333-3333-3333-3333-333333333333';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = _RealHttpOverrides();

  testWidgets('Home Vision report shows reps, form and mistakes', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PostWorkoutReportPage(
          mode: 'home',
          exerciseName: 'Squat',
          reps: 12,
          formScore: 88,
          mistakes: ['Keep your chest up'],
        ),
      ),
    );
    expect(find.text('Vision report — Home'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('88'), findsOneWidget);
    expect(find.text('Keep your chest up'), findsOneWidget);
  });

  testWidgets('Gym report asks completion, RPE and pain safety feedback', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PostWorkoutReportPage(
          mode: 'gym',
          gymDayName: 'Push',
          gymExercises: [
            ExerciseItem(
              exerciseId: 7,
              bodyRegion: 'upper',
              name: 'Bench Press',
              arabicName: 'بنش برس',
              sets: '4 sets × 8 reps',
              arabicSets: '4 × 8',
              cvExercise: '',
            ),
          ],
        ),
      ),
    );
    expect(find.text('Gym report — Schedule'), findsOneWidget);
    expect(find.textContaining('Completion'), findsOneWidget);
    expect(find.textContaining('RPE'), findsOneWidget);
    expect(find.text('I felt pain or discomfort'), findsOneWidget);
  });

  test('report persistence hits workout log + feedback with JWT', () async {
    SharedPreferences.setMockInitialValues({});
    final paths = <String>[];
    final authHeaders = <String?>[];
    final bodies = <Map<String, dynamic>>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      paths.add(request.uri.path);
      authHeaders.add(request.headers.value('authorization'));
      final raw = await utf8.decoder.bind(request).join();
      bodies.add(jsonDecode(raw) as Map<String, dynamic>);
      request.response
        ..headers.contentType = ContentType.json
        ..write(
          jsonEncode({
            'success': true,
            'message': 'ok',
            'data': {'adaptive_action': 'KEEP', 'safety_status': 'SAFE'},
          }),
        );
      await request.response.close();
    });

    await ApiService.setBaseUrl('http://127.0.0.1:${server.port}');
    await ApiService.saveSession({
      'user_id': _user,
      'access_token': 'jwt-report',
      'needs_onboarding': false,
    });

    final log = await ApiService.logWorkout(
      workoutId: 'SQUAT',
      completedSets: 1,
      completedReps: 12,
      notes: 'form_score=88',
    );
    final feedback = await ApiService.submitWorkoutFeedback(
      exerciseId: 7,
      bodyRegion: 'upper',
      weightLifted: 60,
      repsDone: 8,
      setsDone: 4,
      rpe: 8,
      difficulty: 'optimal',
      painDiscomfort: false,
      likedExercise: true,
      completed: true,
    );

    expect(log.success, isTrue);
    expect(feedback.success, isTrue);
    expect(paths, ['/api/v1/workouts/log', '/api/v1/rec/feedback/workout']);
    expect(authHeaders, everyElement(startsWith('Bearer ')));
    expect(bodies.first['user_id'], _user);
    expect(bodies.last['exercise_id'], 7);
    expect(bodies.last['rpe'], 8.0);

    await server.close(force: true);
    await ApiService.setBaseUrl('');
  });
}
