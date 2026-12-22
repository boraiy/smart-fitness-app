import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fit_pro/pages/workout_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('workout screen does not overflow on a small phone', (
    WidgetTester tester,
  ) async {
    final longName = 'Inline Dumbbell Shoulder Press With A Very Long Name';
    final longArabicName = 'ضغط كتف بالدمبل باسم طويل جدا جدا جدا جدا جدا';

    SharedPreferences.setMockInitialValues({
      'training_location': 'home',
      'recommendation_plan': jsonEncode({
        'success': true,
        'data': {
          'workout': {
            'days': [
              {
                'day_name': 'Day 1',
                'exercises': [
                  {
                    'exercise_name': longName,
                    'exercise_name_ar': longArabicName,
                    'sets': 4,
                    'reps': '8-10',
                    'rest_seconds': 90,
                    'cv_exercise': 'SHOULDER_PRESS',
                  },
                  {
                    'exercise_name': longName,
                    'exercise_name_ar': longArabicName,
                    'sets': 3,
                    'reps': 12,
                    'rest_seconds': 60,
                    'cv_exercise': 'PUSH_UP',
                  },
                ],
              },
            ],
          },
        },
      }),
    });

    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(home: WorkoutPage()));
    await tester.pumpAndSettle();

    expect(find.textContaining('SHOULDER_PRESS'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
