import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fit_pro/pages/dashboard_page.dart';
import 'package:fit_pro/pages/model_inputs_page.dart';
import 'package:fit_pro/pages/user_info.dart';
import 'package:fit_pro/services/fitness_plan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Real shape returned by POST /api/v1/rec/recommend.
  final backendPlan = <String, dynamic>{
    'success': true,
    'message': 'Recommendation generated successfully.',
    'data': {
      'assessment': {
        'bmi': 25.1,
        'bmr_kcal': 1700.0,
        'tdee_kcal': 2635.0,
        'target_calories': 2450.0,
        'protein_g': 160.0,
        'carbs_g': 240.0,
        'fat_g': 65.0,
      },
      'nutrition': {
        'target_calories': 2450.0,
        'target_protein_g': 160.0,
        'target_carbs_g': 240.0,
        'target_fat_g': 65.0,
        'actual_calories': 2430.0,
        'actual_protein_g': 158.0,
        'actual_carbs_g': 238.0,
        'actual_fat_g': 64.0,
        'meals': [
          {
            'meal_name': 'Breakfast',
            'meal_calories': 620.5,
            'meal_protein_g': 30.0,
            'meal_carbs_g': 80.0,
            'meal_fat_g': 18.0,
            'foods': [
              {
                'food_name': 'Rolled Oats',
                'food_name_arabic': 'شوفان',
                'quantity': 1.5,
                'serving_unit': '100 g',
                'calories': 450.0,
                'protein_g': 15.0,
                'carbs_g': 70.0,
                'fat_g': 8.0,
              },
            ],
          },
          {
            'meal_name': 'Lunch',
            'meal_calories': 780.0,
            'meal_protein_g': 45.0,
            'meal_carbs_g': 90.0,
            'meal_fat_g': 22.0,
            'foods': [],
          },
        ],
      },
      'workout': {
        'split_type': 'Strength A',
        'training_days': 3,
        'days': [
          {
            'day_name': 'Day 1 — Upper',
            'exercises': [
              {
                'exercise_name': 'Incline Dumbbell Press',
                'exercise_name_ar': 'بريس دمبل مائل',
                'sets': '4',
                'reps': '8-10',
                'rest_seconds': '90',
              },
              {
                'exercise_name': 'Dumbbell Goblet Squat',
                'exercise_name_ar': 'جوبلت سكوات دمبل',
                'sets': '3',
                'reps': '12',
                'rest_seconds': '60',
              },
            ],
          },
        ],
      },
      'progression': {'action': 'INCREASE_LOAD', 'confidence': 0.87},
      'metadata': {'model_type': 'Random Forest Classifier'},
      'warnings': ['Use controlled tempo.'],
    },
  };

  test('plan parser reads the real backend response keys', () {
    final plan = FitnessPlan.fromMap(
      backendPlan,
      now: DateTime(2026, 12, 26),
    ); // Saturday

    expect(plan.caloriesTarget, 2450);
    expect(plan.proteinG, 160);
    expect(plan.carbsG, 240);
    expect(plan.fatG, 65);
    expect(plan.bmi, 25.1);
    expect(plan.bmrKcal, 1700);
    expect(plan.tdeeKcal, 2635);
    expect(plan.actualCalories, 2430);
    expect(plan.workoutTitle, 'Day 1 — Upper');
    expect(plan.splitType, 'Strength A');
    expect(plan.progressionAction, 'INCREASE_LOAD');
    expect(plan.progressionConfidence, 0.87);
    expect(plan.modelType, 'Random Forest Classifier');
    expect(plan.meals.length, 2);
    expect(plan.nutritionMeals.length, 2);
    expect(plan.nutritionMeals.first.calories, 620.5);
    expect(plan.nutritionMeals.first.foods.single.name, 'Rolled Oats');
    expect(plan.nutritionMeals.first.description(true), contains('شوفان'));
    expect(plan.exercises.length, 2);
    expect(
      plan.exercises.first.cvExercise,
      '',
    ); // incline press is gym work, not tracked as push-up
    expect(
      plan.exercises.last.cvExercise,
      '',
    ); // goblet squat is not bodyweight squat tracking
    expect(plan.exercises.first.sets, '4 sets × 8-10 reps · 90s rest');
    expect(plan.exercises.first.arabicName, 'بريس دمبل مائل');
  });

  testWidgets('dashboard shows the values returned by the model', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'recommendation_plan': jsonEncode(backendPlan),
      'auth_user_id': '11111111-1111-1111-1111-111111111111',
      'auth_access_token': 'test-jwt',
      'auth_full_name': 'Test Athlete',
    });

    await tester.pumpWidget(const MaterialApp(home: DashboardPage()));
    await tester.pumpAndSettle();

    expect(find.textContaining('AI plan ready'), findsOneWidget);
    expect(find.textContaining('2450'), findsWidgets);
    expect(find.textContaining('160g'), findsOneWidget);
    expect(find.textContaining('240g'), findsOneWidget);
    expect(find.textContaining('65g'), findsOneWidget);
    expect(find.textContaining('exercises'), findsWidgets);

    expect(find.textContaining('BMR: 1700 kcal'), findsOneWidget);
    expect(find.textContaining('TDEE: 2635 kcal'), findsOneWidget);
    expect(find.textContaining('Random Forest Classifier'), findsOneWidget);
    expect(find.textContaining('INCREASE_LOAD'), findsOneWidget);
  });

  testWidgets('user info pre-fills answers saved in SharedPreferences', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_profile': jsonEncode({
        'user_id': '11111111-1111-1111-1111-111111111111',
        'age': 31,
        'gender': 'Female',
        'weight_kg': 62.0,
        'height_cm': 168.0,
        'goal': 'Build Muscle',
      }),
    });

    await tester.pumpWidget(const MaterialApp(home: UserInfoPage()));
    await tester.pumpAndSettle();

    expect(find.text('168'), findsOneWidget);
    expect(find.text('62'), findsOneWidget);
    expect(find.text('31'), findsOneWidget);
  });

  testWidgets('model inputs pre-fill days, meals and budget', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_profile': jsonEncode({
        'user_id': '11111111-1111-1111-1111-111111111111',
        'training_days': 5,
        'meals_per_day': 6,
        'fitness_level': 'intermediate',
        'minimum_budget': 40,
        'maximum_budget': 120,
        'currency': 'SAR',
      }),
    });

    await tester.pumpWidget(const MaterialApp(home: ModelInputsPage()));
    await tester.pumpAndSettle();

    expect(find.text('5 days/week'), findsOneWidget);
    expect(find.text('6 meals'), findsOneWidget);
    expect(find.text('SAR'), findsOneWidget);
    final controllers = tester
        .widgetList<TextField>(find.byType(TextField))
        .map((field) => field.controller?.text ?? '')
        .toList();
    expect(controllers, contains('40'));
    expect(controllers, contains('120'));
    expect(controllers, contains('SAR'));
  });
}
