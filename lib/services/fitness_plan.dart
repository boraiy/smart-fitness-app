import 'package:flutter/foundation.dart';

/// ============================================================
/// FIT PRO - Backend model response -> UI model
/// ============================================================
/// Source of truth: smart-fitness-backend/app/recommendation/schemas.py
///
/// POST /api/v1/rec/recommend returns:
///   { success, message, data: {
///       assessment: {bmi, bmr_kcal, tdee_kcal, target_calories, protein_g, ...},
///       nutrition:  {target_calories, target_protein_g, target_carbs_g,
///                    target_fat_g, actual_*, meals: [...]},
///       workout:    {split_type, days: [{day_name, exercises: [
///                      {exercise_name, exercise_name_ar, sets, reps, ...}]}]},
///       progression:{action, confidence, ...},
///       metadata:   {model_type, model_used, ...},
///       warnings: [...]
///   }}
/// ============================================================

/// Convenience readers for a single JSON map.
String _text(
  Map<String, dynamic> map,
  List<String> keys,
) =>
    _firstString([map], keys) ?? '';

double _number(
  Map<String, dynamic> map,
  List<String> keys,
) =>
    (_firstNum([map], keys) ?? 0).toDouble();

/// One food inside a meal returned by the nutrition phase.
class NutritionFood {
  final String name;
  final String nameArabic;
  final double quantity;
  final String servingUnit;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double cost;
  final double servingWeightG;

  const NutritionFood({
    required this.name,
    required this.nameArabic,
    required this.quantity,
    required this.servingUnit,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.cost,
    required this.servingWeightG,
  });

  factory NutritionFood.fromJson(Map<String, dynamic> json) {
    return NutritionFood(
      name: _text(json, const ['food_name', 'name']).isEmpty
          ? 'Food'
          : _text(json, const ['food_name', 'name']),
      nameArabic: _text(json, const [
        'food_name_arabic',
        'name_ar',
        'name_arabic',
      ]),
      quantity: _number(json, const ['quantity']),
      servingUnit: _text(json, const ['serving_unit']),
      calories: _number(json, const ['calories', 'kcal']),
      proteinG: _number(json, const ['protein_g']),
      carbsG: _number(json, const ['carbs_g']),
      fatG: _number(json, const ['fat_g']),
      cost: _number(json, const ['cost']),
      servingWeightG: _number(json, const ['serving_weight_g']),
    );
  }

  String displayName(bool isArabic) =>
      isArabic && nameArabic.isNotEmpty ? nameArabic : name;

  String get servingLabel =>
      quantity > 0 ? '$quantity $servingUnit'.trim() : servingUnit;
}

/// One meal returned by the nutrition phase.
class NutritionMeal {
  final String name;
  final List<NutritionFood> foods;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double cost;

  const NutritionMeal({
    required this.name,
    required this.foods,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.cost,
  });

  factory NutritionMeal.fromJson(Map<String, dynamic> json) {
    final foods = json['foods'] is List
        ? (json['foods'] as List)
            .whereType<Map>()
            .map(
              (food) => NutritionFood.fromJson(
                Map<String, dynamic>.from(food),
              ),
            )
            .toList()
        : <NutritionFood>[];

    return NutritionMeal(
      name: _text(json, const ['meal_name', 'name', 'title']).isEmpty
          ? 'Meal'
          : _text(json, const ['meal_name', 'name', 'title']),
      foods: foods,
      calories: _number(json, const ['meal_calories', 'calories']),
      proteinG: _number(json, const ['meal_protein_g', 'protein_g']),
      carbsG: _number(json, const ['meal_carbs_g', 'carbs_g']),
      fatG: _number(json, const ['meal_fat_g', 'fat_g']),
      cost: _number(json, const ['meal_cost', 'cost']),
    );
  }

  String localizedName(bool isArabic) {
    if (!isArabic) return name;
    switch (name.toLowerCase()) {
      case 'breakfast':
        return 'الفطار';
      case 'lunch':
        return 'الغداء';
      case 'dinner':
        return 'العشاء';
      case 'snack':
        return 'سناك';
      case 'pre-workout':
        return 'قبل التمرين';
      default:
        return name;
    }
  }

  String description(bool isArabic) {
    if (foods.isEmpty) return isArabic ? 'لا توجد أطعمة' : 'No foods listed';
    return foods
        .map(
          (food) =>
              '${food.displayName(isArabic)} (${food.servingLabel})',
        )
        .join(' • ');
  }
}

class ExerciseItem {
  final String name;
  final String arabicName;
  final String sets;
  final String arabicSets;
  final String cvExercise;
  final String videoUrl;

  const ExerciseItem({
    required this.name,
    required this.arabicName,
    required this.sets,
    required this.arabicSets,
    required this.cvExercise,
    this.videoUrl = '',
  });

  /// Shape used by the existing workout-page widgets.
  Map<String, dynamic> toUiMap({bool active = false}) {
    final resolvedVideo = videoUrl.isNotEmpty
        ? videoUrl
        : resolveVideoUrl(name, cvExercise);
    return {
      'name': name,
      'arabicName': arabicName,
      'sets': sets,
      'arabicSets': arabicSets,
      'cvExercise': cvExercise,
      'videoUrl': resolvedVideo,
      'active': active,
    };
  }

  /// Keys accepted by /api/v1/live/ws/track/{exercise_name}.
  /// Taken from ExerciseType in app/services/cv_engine.py.
  static const Set<String> supportedCvKeys = <String>{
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
  };

  static ExerciseItem fromJson(dynamic value) {
    if (value is String) {
      final name = _prettyName(value);
      final cvKey = inferCvKey(name);
      return ExerciseItem(
        name: name,
        arabicName: name,
        sets: '3 sets × 10 reps',
        arabicSets: '٣ مجموعات × ١٠ تكرارات',
        cvExercise: cvKey,
        videoUrl: resolveVideoUrl(name, cvKey),
      );
    }

    if (value is! Map) {
      return ExerciseItem(
        name: 'Exercise',
        arabicName: 'تمرين',
        sets: '3 sets × 10 reps',
        arabicSets: '٣ مجموعات × ١٠ تكرارات',
        cvExercise: 'PUSH_UP',
        videoUrl: resolveVideoUrl('Push Up', 'PUSH_UP'),
      );
    }

    final map = Map<String, dynamic>.from(value);

    final name = _firstString(map, const [
          'exercise_name',
          'name_en',
          'name',
          'exerciseName',
          'title',
          'exercise',
          'label',
          'workout_name',
        ]) ??
        'Exercise';

    final arabicName = _firstString(map, const [
          'exercise_name_ar',
          'name_ar',
          'arabic_name',
          'arabicName',
          'name_arabic',
        ]) ??
        name;

    final setsCount = _firstString(map, const [
      'sets',
      'set_count',
      'num_sets',
      'default_sets',
    ]);
    final repsCount = _firstString(map, const [
      'reps',
      'reps_per_set',
      'repetitions',
      'default_reps',
    ]);
    final rest = _firstString(map, const [
      'rest_seconds',
      'restSeconds',
      'rest',
    ]);

    String sets;
    if (setsCount != null && repsCount != null) {
      sets = '$setsCount sets × $repsCount reps';
    } else if (setsCount != null) {
      sets = '$setsCount sets';
    } else if (repsCount != null) {
      sets = '$repsCount reps';
    } else {
      sets = _firstString(map, const [
            'sets_reps_duration',
            'sets_reps',
            'prescription',
            'instructions',
            'description',
          ]) ??
          '3 sets × 10 reps';
    }

    if (rest != null && rest.isNotEmpty) {
      sets = '$sets · ${rest}s rest';
    }

    final rawCv = _firstString(map, const [
      'cv_exercise_key',
      'cv_key',
      'cvKey',
      'cv_exercise',
      'cvExercise',
      'tracking_key',
      'exercise_type',
      'code',
      'key',
    ]);

    final cvKey = normaliseCvKey(rawCv) ?? inferCvKey(name);
    final rawVideoUrl = _firstString(map, const [
      'video_url',
      'videoUrl',
      'youtube_url',
      'youtubeUrl',
    ]);

    return ExerciseItem(
      name: name,
      arabicName: arabicName,
      sets: sets,
      arabicSets: _firstString(map, const [
            'arabic_sets',
            'sets_ar',
            'arabicSets',
          ]) ??
          sets,
      cvExercise: cvKey,
      videoUrl: resolveVideoUrl(name, cvKey, rawVideoUrl),
    );
  }

  static String? normaliseCvKey(String? value) {
    if (value == null) return null;

    var key = value.trim().toUpperCase().replaceAll('-', '_').replaceAll(' ', '_');
    const aliases = <String, String>{
      'PUSHUP': 'PUSH_UP',
      'PUSH_UPS': 'PUSH_UP',
      'PUSHUPS': 'PUSH_UP',
      'BICEP_CURLS': 'BICEP_CURL',
      'HAMMER_CURLS': 'HAMMER_CURL',
      'SQUATS': 'SQUAT',
      'WALL_SITS': 'WALL_SIT',
      'WALLSIT': 'WALL_SIT',
      'LUNGES': 'LUNGE',
      'GLUTE_BRIDGE': 'GLUTE_BRIDGE',
      'GLUTE_BRIDGES': 'GLUTE_BRIDGE',
      'CHEST_FLY': 'CHEST_FLY',
      'CHEST_FLIES': 'CHEST_FLY',
      'CHEST_FLYS': 'CHEST_FLY',
      'SUPERMANS': 'SUPERMAN',
      'BENT_OVER_ROW': 'BENT_OVER_ROW',
      'BENT_OVER_ROWS': 'BENT_OVER_ROW',
      'SHOULDER_PRESSES': 'SHOULDER_PRESS',
      'LATERAL_RAISES': 'LATERAL_RAISE',
      'CHAIR_DIPS': 'DIPS',
      'DIP': 'DIPS',
      'OVERHEAD_TRICEPS': 'OVERHEAD_TRICEP',
      'PLANKS': 'PLANK',
      'LEG_RAISES': 'LEG_RAISE',
    };
    key = aliases[key] ?? key;
    return supportedCvKeys.contains(key) ? key : null;
  }

  /// Maps the backend exercise names (English or Arabic) to a supported CV
  /// tracking key. The name shown to the user stays exactly as the backend
  /// sent it; only the WebSocket key is translated.
  static String inferCvKey(String name) {
    final value = name.toLowerCase();

    if (value.contains('hammer') || value.contains('مطرقة')) {
      return 'HAMMER_CURL';
    }
    if (value.contains('wall') || value.contains('حائط') || value.contains('وول سيت')) {
      return 'WALL_SIT';
    }
    if (value.contains('glute') || value.contains('bridge') || value.contains('جسر')) {
      return 'GLUTE_BRIDGE';
    }
    if (value.contains('fly') || value.contains('تفتيح')) {
      return 'CHEST_FLY';
    }
    if (value.contains('bent') || value.contains('row') || value.contains('سحب')) {
      return 'BENT_OVER_ROW';
    }
    if (value.contains('overhead') || value.contains('tricep') || value.contains('ترايسبس خلف')) {
      return 'OVERHEAD_TRICEP';
    }
    if (value.contains('leg raise') || value.contains('رفع الساق')) {
      return 'LEG_RAISE';
    }
    if (value.contains('سكوات') ||
        value.contains('هاك') ||
        value.contains('squat') ||
        value.contains('leg press') ||
        value.contains('step-up') ||
        value.contains('step up')) {
      return 'SQUAT';
    }
    if (value.contains('لنج') ||
        value.contains('lunge') ||
        value.contains('split') ||
        value.contains('بلغاري')) {
      return 'LUNGE';
    }
    if (value.contains('lateral') || value.contains('رفرفة جانبية')) {
      return 'LATERAL_RAISE';
    }
    if (value.contains('كتف') ||
        value.contains('shoulder') ||
        value.contains('front raise') ||
        value.contains('deltoid')) {
      return 'SHOULDER_PRESS';
    }
    if (value.contains('ديبس') || value.contains('dip') || value.contains('غطس')) {
      return 'DIPS';
    }
    if (value.contains('بلانك') ||
        value.contains('plank') ||
        value.contains('crunch') ||
        value.contains('core') ||
        value.contains('بطن')) {
      return 'PLANK';
    }
    if (value.contains('سوبرمان') ||
        value.contains('superman') ||
        value.contains('deadlift') ||
        value.contains('back extension') ||
        value.contains('ظهر')) {
      return 'SUPERMAN';
    }
    if (value.contains('كيرل') ||
        value.contains('curl') ||
        value.contains('bicep')) {
      return 'BICEP_CURL';
    }
    if (value.contains('بريس') ||
        value.contains('فراشة') ||
        value.contains('push') ||
        value.contains('bench') ||
        value.contains('chest') ||
        value.contains('صدر')) {
      return 'PUSH_UP';
    }

    return 'PUSH_UP';
  }

  /// Resolves a verified YouTube tutorial URL for both Gym and Home exercises.
  static String resolveVideoUrl(
    String name,
    String cvKey, [
    String? rawUrl,
  ]) {
    final candidate = rawUrl?.trim() ?? '';
    if (candidate.isNotEmpty &&
        (candidate.contains('youtube.com/') ||
            candidate.contains('youtu.be/'))) {
      return candidate;
    }

    const yt = 'https://www.youtube.com/watch?v=';
    const coreByCv = <String, String>{
      'BICEP_CURL': '${yt}MKWBV29S6c0',
      'HAMMER_CURL': '${yt}Hy5L3-QJETc',
      'SQUAT': '${yt}8uoaYwS6iFM',
      'WALL_SIT': '${yt}cWTZ8Am1Ee0',
      'LUNGE': '${yt}HIM0GrawvAU',
      'GLUTE_BRIDGE': '${yt}LORVjN2bg5o',
      'PUSH_UP': '${yt}pKZ-lkKKMws',
      'CHEST_FLY': '${yt}rk8YayRoTRQ',
      'SUPERMAN': '${yt}nuKDHrBlpFs',
      'BENT_OVER_ROW': '${yt}6gvmcqr226U',
      'SHOULDER_PRESS': '${yt}k6tzKisR3NY',
      'LATERAL_RAISE': '${yt}Kl3LEzQ5Zqs',
      'DIPS': '${yt}4ua3MzaU0QU',
      'OVERHEAD_TRICEP': '${yt}b_r_LW4HEcM',
      'PLANK': '${yt}v25dawSzRTM',
      'LEG_RAISE': '${yt}3oIpxsn6FxQ',
    };

    final n = name.toLowerCase();
    // Specific Gym & Home movement patterns (most specific first)
    if (n.contains('bulgarian')) return '${yt}or1frhkjBDc';
    if (n.contains('goblet') || n.contains('جوبلت')) return '${yt}lRYBbchqxtI';
    if (n.contains('hack squat') || n.contains('هاك')) return '${yt}g9i05umL5vc';
    if (n.contains('sumo squat')) return '${yt}bRCjBCtBGIo';
    if (n.contains('wall sit') || n.contains('حائط') || n.contains('وول سيت')) {
      return '${yt}cWTZ8Am1Ee0';
    }
    if (n.contains('hip thrust')) return '${yt}wYT_Ru0yGD0';
    if (n.contains('glute bridge') || n.contains('رفع الحوض') || n.contains('جسر')) {
      return '${yt}LORVjN2bg5o';
    }
    if (n.contains('abduction') || n.contains('abductor')) return '${yt}tu4o4quPv2k';
    if (n.contains('step up') || n.contains('step-up')) return '${yt}PzDbmqL6qo8';
    if (n.contains('leg press')) return '${yt}EotSw18oR9w';
    if (n.contains('leg extension')) return '${yt}w72YiHz15CA';
    if (n.contains('leg curl') || n.contains('hamstring curl')) return '${yt}xdbEG3xGLI8';
    if (n.contains('calf raise')) return '${yt}BxfKOyI8sUg';
    if (n.contains('leg raise') || n.contains('رفع الساق')) return '${yt}3oIpxsn6FxQ';
    if (n.contains('russian twist')) return '${yt}MKfv0WiTeEQ';
    if (n.contains('side bend')) return '${yt}44DazvtgpGE';
    if (n.contains('crunch') || n.contains('sit-up') || n.contains('sit up')) {
      return '${yt}3zJxX6PvwCc';
    }
    if (n.contains('plank') || n.contains('بلانك')) return '${yt}v25dawSzRTM';
    if (n.contains('incline') && (n.contains('press') || n.contains('bench') || n.contains('بريس') || n.contains('مائل'))) {
      return '${yt}8fXfwG4ftaQ';
    }
    if (n.contains('decline') && (n.contains('press') || n.contains('bench'))) {
      return '${yt}a-UFQE4oxWY';
    }
    if (n.contains('pec deck') || n.contains('machine fly')) return '${yt}a9vQ_hwIksU';
    if (n.contains('chest press machine') || n.contains('machine chest press')) {
      return '${yt}Qu7-ceCvq7w';
    }
    if (n.contains('bench press') || n.contains('flat') && n.contains('press')) {
      return '${yt}mTaiQemkEpU';
    }
    if (n.contains('push up') || n.contains('push-up') || n.contains('pushup') || n.contains('ضغط')) {
      return '${yt}pKZ-lkKKMws';
    }
    if (n.contains('chest fly') || n.contains('fly') || n.contains('تفتيح')) {
      return '${yt}rk8YayRoTRQ';
    }
    if ((n.contains('single') || n.contains('one arm') || n.contains('one-arm')) && n.contains('row')) {
      return '${yt}i9BJwVCK5VQ';
    }
    if (n.contains('t-bar') || n.contains('t bar')) return '${yt}Nm3M-4fmprk';
    if (n.contains('seated') && n.contains('row')) return '${yt}vwHG9Jfu4sw';
    if (n.contains('pulldown') || n.contains('pull-up') || n.contains('pull up') || n.contains('pullup')) {
      return '${yt}bNmvKpJSWKM';
    }
    if (n.contains('pullover')) return '${yt}JdzaVp3zEAM';
    if (n.contains('shrug')) return '${yt}rFsSeClGnNA';
    if (n.contains('rear delt') || n.contains('reverse fly') || n.contains('face pull')) {
      return '${yt}LsT-bR_zxLo';
    }
    if (n.contains('rdl') || n.contains('romanian') || n.contains('deadlift')) {
      return '${yt}hu3jRvTc_po';
    }
    if (n.contains('back extension') || n.contains('hyperextension')) {
      return '${yt}upxW1WlptUE';
    }
    if (n.contains('bent') && n.contains('row')) return '${yt}6gvmcqr226U';
    if (n.contains('superman') || n.contains('سوبرمان')) return '${yt}nuKDHrBlpFs';
    if (n.contains('arnold')) return '${yt}AjB-UXErljM';
    if (n.contains('front raise')) return '${yt}h9xfpTrAvkE';
    if (n.contains('lateral') || n.contains('رفرفة جانبية')) return '${yt}Kl3LEzQ5Zqs';
    if (n.contains('shoulder') || n.contains('كتف') || n.contains('overhead press')) {
      return '${yt}k6tzKisR3NY';
    }
    if (n.contains('preacher')) return '${yt}eYrAV7rnol0';
    if (n.contains('concentration')) return '${yt}EjUnEEfTSEY';
    if (n.contains('hammer') || n.contains('مطرقة')) return '${yt}Hy5L3-QJETc';
    if (n.contains('wrist') || n.contains('forearm')) return '${yt}8E_QAKxdbu0';
    if (n.contains('farmer')) return '${yt}1uOs1hP3u4A';
    if (n.contains('curl') || n.contains('كيرل') || n.contains('bicep')) {
      return '${yt}MKWBV29S6c0';
    }
    if (n.contains('skull') || n.contains('lying tricep')) return '${yt}Mq9eoGIiCSU';
    if (n.contains('kickback')) return '${yt}WhBxKbe1-NU';
    if (n.contains('assisted dip')) return '${yt}pMarNxAvHPc';
    if (n.contains('dip') || n.contains('ديبس') || n.contains('غطس')) return '${yt}4ua3MzaU0QU';
    if (n.contains('tricep') || n.contains('ترايسبس') || n.contains('pushdown')) {
      return '${yt}b_r_LW4HEcM';
    }
    if (n.contains('lunge') || n.contains('لنج') || n.contains('split')) {
      return '${yt}HIM0GrawvAU';
    }
    if (n.contains('squat') || n.contains('سكوات')) return '${yt}8uoaYwS6iFM';
    if (n.contains('warm') || n.contains('mobility') || n.contains('stretch')) {
      return '${yt}OcPs3x1vX1A';
    }

    final normCv = normaliseCvKey(cvKey) ?? cvKey.trim().toUpperCase();
    return coreByCv[normCv] ?? '${yt}8uoaYwS6iFM';
  }

  static String _prettyName(String value) {
    final cleaned = value.replaceAll('_', ' ').trim();
    if (cleaned.isEmpty) return 'Exercise';
    return cleaned
        .split(RegExp(r'\s+'))
        .map((word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}')
        .join(' ');
  }

  static String? _firstString(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value == null) continue;
      final text = value.toString().trim();
      if (text.isNotEmpty) return text;
    }
    return null;
  }
}

/// ============================================================
/// Normalised plan returned by /api/v1/rec/recommend
/// ============================================================

class FitnessPlan {
  final int caloriesTarget;
  final double proteinG;
  final double carbsG;
  final double fatG;

  final double bmi;
  final double bmrKcal;
  final double tdeeKcal;
  final double actualCalories;
  final double actualProteinG;
  final double actualCarbsG;
  final double actualFatG;

  final String workoutTitle;
  final String splitType;
  final int trainingDays;
  final int workoutMinutes;
  final int workoutCalories;
  final List<ExerciseItem> exercises;

  final String progressionAction;
  final double progressionConfidence;
  final String modelType;
  final List<String> warnings;
  final List<String> meals;

  /// Full nutrition output: meals, foods and per-meal macros.
  final List<NutritionMeal> nutritionMeals;
  final List<String> nutritionWarnings;
  final double actualDailyCost;
  final bool budgetFeasible;

  final Map<String, dynamic> raw;

  const FitnessPlan({
    required this.caloriesTarget,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.bmi,
    required this.bmrKcal,
    required this.tdeeKcal,
    required this.actualCalories,
    required this.actualProteinG,
    required this.actualCarbsG,
    required this.actualFatG,
    required this.workoutTitle,
    required this.splitType,
    required this.trainingDays,
    required this.workoutMinutes,
    required this.workoutCalories,
    required this.exercises,
    required this.progressionAction,
    required this.progressionConfidence,
    required this.modelType,
    required this.warnings,
    required this.meals,
    required this.nutritionMeals,
    required this.nutritionWarnings,
    required this.actualDailyCost,
    required this.budgetFeasible,
    required this.raw,
  });

  factory FitnessPlan.fromMap(Map<String, dynamic> source) {
    final root = _unwrap(source);

    final assessment = _nestedMap(root, const ['assessment']);
    final nutrition = _nestedMap(root, const [
      'nutrition',
      'nutrition_plan',
      'diet',
      'meal_plan',
    ]);
    final workout = _nestedMap(root, const [
      'workout',
      'workout_plan',
      'training_plan',
      'training',
    ]);
    final progression = _nestedMap(root, const ['progression']);
    final metadata = _nestedMap(root, const ['metadata']);

    var macros = _nestedMap(root, const ['macros', 'macro_targets']);
    if (macros.isEmpty) {
      macros = _nestedMap(nutrition, const ['macros', 'macro_targets']);
    }

    final days = workout['days'] is List
        ? List<dynamic>.from(workout['days'] as List)
        : <dynamic>[];
    final today = days.isNotEmpty && days.first is Map
        ? Map<String, dynamic>.from(days.first as Map)
        : <String, dynamic>{};

    final calories = _firstNum([
          assessment,
          nutrition,
          workout,
          root,
        ], const [
          'target_calories',
          'daily_calories',
          'calories_target',
          'calorie_target',
          'target_kcal',
          'calories',
          'kcal',
          'tdee_kcal',
        ]) ??
        2200;

    double macro(String key, double fallback) {
      final names = <String>[
        'target_${key}_g',
        '${key}_g',
        key,
        if (key == 'protein') 'protein_grams',
        if (key == 'carbs') 'carbohydrates',
        if (key == 'fat') 'fats',
      ];
      return _firstNum([
            nutrition,
            assessment,
            macros,
            root,
          ], names)
          ?.toDouble() ??
          fallback;
    }

    double actual(String key) {
      return _firstNum([
            nutrition,
            root,
          ], [
            'actual_${key}_g',
            if (key == 'calories') 'actual_calories',
            '${key}_g',
          ])
          ?.toDouble() ??
          0;
    }

    final parsedExercises = _todayExercises(
      root: root,
      workout: workout,
      today: today,
    );

    final title = _firstString([
          today,
          workout,
          root,
        ], const [
          'day_name',
          'title',
          'name',
          'split_type',
          'focus',
          'workout_name',
        ]) ??
        'Upper Body Push';

    final minutes = _firstNum([
          today,
          workout,
          root,
        ], const [
          'duration_minutes',
          'total_minutes',
          'minutes',
          'duration',
        ]) ??
        45;

    final workoutKcal = _firstNum([
          today,
          workout,
          root,
        ], const [
          'calories_burned',
          'burned_calories',
          'workout_calories',
          'kcal_burned',
        ]) ??
        380;

    final warnings = root['warnings'] is List
        ? (root['warnings'] as List)
            .map((item) => item.toString())
            .where((item) => item.trim().isNotEmpty)
            .toList()
        : <String>[];

    final nutritionMeals = nutrition['meals'] is List
        ? (nutrition['meals'] as List)
            .whereType<Map>()
            .map(
              (meal) => NutritionMeal.fromJson(
                Map<String, dynamic>.from(meal),
              ),
            )
            .toList()
        : <NutritionMeal>[];

    // Keep the old name-only list for existing widgets/tests.
    final meals = nutritionMeals.map((meal) => meal.name).toList();

    final nutritionWarnings = nutrition['warnings'] is List
        ? (nutrition['warnings'] as List)
            .map((item) => item.toString())
            .where((item) => item.trim().isNotEmpty)
            .toList()
        : <String>[];

    final plan = FitnessPlan(
      caloriesTarget: calories.round(),
      proteinG: macro('protein', 98),
      carbsG: macro('carbs', 145),
      fatG: macro('fat', 42),
      bmi: (_firstNum([assessment], const ['bmi']) ?? 0).toDouble(),
      bmrKcal:
          (_firstNum([assessment, root], const ['bmr_kcal', 'bmr']) ?? 0)
              .toDouble(),
      tdeeKcal:
          (_firstNum([assessment, root], const ['tdee_kcal', 'tdee']) ?? 0)
              .toDouble(),
      actualCalories: actual('calories'),
      actualProteinG: actual('protein'),
      actualCarbsG: actual('carbs'),
      actualFatG: actual('fat'),
      workoutTitle: title,
      splitType: _firstString([workout], const ['split_type']) ?? '',
      trainingDays: (_firstNum([workout, assessment, root], const [
            'training_days',
          ]) ??
          3)
          .round(),
      workoutMinutes: minutes.round(),
      workoutCalories: workoutKcal.round(),
      exercises: parsedExercises,
      progressionAction:
          _firstString([progression], const ['action']) ?? '',
      progressionConfidence:
          (_firstNum([progression], const ['confidence']) ?? 0).toDouble(),
      modelType: _firstString([metadata, root], const ['model_type']) ?? '',
      warnings: warnings,
      meals: meals,
      nutritionMeals: nutritionMeals,
      nutritionWarnings: nutritionWarnings,
      actualDailyCost:
          (_firstNum([nutrition], const ['actual_daily_cost']) ?? 0)
              .toDouble(),
      budgetFeasible:
          _firstBool([nutrition], const ['budget_feasible']) ?? true,
      raw: root,
    );

    debugPrint(
      '[Plan] parsed model output — calories=${plan.caloriesTarget} '
      'protein=${plan.proteinG.round()}g carbs=${plan.carbsG.round()}g '
      'fat=${plan.fatG.round()}g bmi=${plan.bmi} '
      'bmr=${plan.bmrKcal.round()} tdee=${plan.tdeeKcal.round()} '
      'exercises=${plan.exercises.length} action=${plan.progressionAction}',
    );

    return plan;
  }

  static String get exercisesFallbackTitle => 'Upper Body Push';

  /// The backend returns weekly days; the dashboard/workout page show the
  /// first (today's) session. Older payloads may carry a flat exercise list.
  static List<ExerciseItem> _todayExercises({
    required Map<String, dynamic> root,
    required Map<String, dynamic> workout,
    required Map<String, dynamic> today,
  }) {
    final candidates = <dynamic>[
      today['exercises'],
      workout['exercises'],
      root['exercises'],
      root['workout_exercises'],
      root['recommended_exercises'],
      if (root['workout'] is Map)
        (root['workout'] as Map)['exercises'],
      if (root['plan'] is Map)
        (root['plan'] as Map)['exercises'],
    ];

    for (final source in candidates) {
      final parsed = parseExercises(source);
      if (parsed.isNotEmpty) return parsed;
    }
    return const <ExerciseItem>[];
  }

  /// Accepts a list of exercise maps/strings, a map with `exercises`,
  /// `items`, `results`, `supported_exercises` or `data`, or a list of day
  /// maps that contain their own `exercises` list.
  static List<ExerciseItem> parseExercises(dynamic value) {
    if (value is Map) {
      final map = Map<String, dynamic>.from(value);
      for (final key in const [
        'exercises',
        'items',
        'results',
        'supported_exercises',
        'data',
        'workout_exercises',
      ]) {
        if (map[key] is List) return parseExercises(map[key]);
      }
      return const <ExerciseItem>[];
    }

    if (value is! List) return const <ExerciseItem>[];

    final result = <ExerciseItem>[];

    for (final item in value) {
      if (item is Map && item['exercises'] is List) {
        result.addAll(parseExercises(item['exercises']));
        continue;
      }
      result.add(ExerciseItem.fromJson(item));
    }

    return result;
  }

  static List<ExerciseItem> get defaultExercises => const [
        ExerciseItem(
          name: 'Incline Dumbbell Press',
          arabicName: 'بريس دمبل مائل',
          sets: '3 sets × 10 reps',
          arabicSets: '٣ مجموعات × ١٠ تكرارات',
          cvExercise: 'PUSH_UP',
        ),
        ExerciseItem(
          name: 'Dumbbell Goblet Squat',
          arabicName: 'جوبلت سكوات دمبل',
          sets: '3 sets × 12 reps',
          arabicSets: '٣ مجموعات × ١٢ تكرار',
          cvExercise: 'SQUAT',
        ),
        ExerciseItem(
          name: 'Dumbbell Reverse Lunge',
          arabicName: 'لنج خلفي دمبل',
          sets: '3 sets × 10 reps',
          arabicSets: '٣ مجموعات × ١٠ تكرار',
          cvExercise: 'LUNGE',
        ),
        ExerciseItem(
          name: 'Dumbbell Shoulder Press',
          arabicName: 'ضغط كتف بالدمبل',
          sets: '3 sets × 12 reps',
          arabicSets: '٣ مجموعات × ١٢ تكرار',
          cvExercise: 'SHOULDER_PRESS',
        ),
      ];

  // ==========================================================
  // Helpers
  // ==========================================================

  static Map<String, dynamic> _unwrap(Map<String, dynamic> source) {
    Map<String, dynamic> current = Map<String, dynamic>.from(source);

    for (var i = 0; i < 3; i++) {
      final data = current['data'];
      final plan = current['plan'];

      if (data is Map && (current['success'] == true || !_looksLikePlan(current))) {
        current = Map<String, dynamic>.from(data);
        continue;
      }
      if (plan is Map && !_looksLikePlan(current)) {
        current = Map<String, dynamic>.from(plan);
        continue;
      }
      break;
    }

    return current;
  }

  static bool _looksLikePlan(Map<String, dynamic> map) {
    const keys = <String>{
      'assessment',
      'nutrition',
      'workout',
      'progression',
      'metadata',
      'exercises',
      'workout_plan',
      'nutrition_plan',
      'calories',
      'target_calories',
      'macros',
      'meal_plan',
    };
    return map.keys.any(keys.contains);
  }

  static Map<String, dynamic> _nestedMap(
    Map<String, dynamic> root,
    List<String> keys,
  ) {
    for (final key in keys) {
      final value = root[key];
      if (value is Map) return Map<String, dynamic>.from(value);
    }
    return const <String, dynamic>{};
  }
}

/// Shared readers used by both the plan parser and the nutrition models.
String? _firstString(List<Map<String, dynamic>> maps, List<String> keys) {
  for (final map in maps) {
    for (final key in keys) {
      final value = map[key];
      if (value == null) continue;
      final text = value.toString().trim();
      if (text.isNotEmpty) return text;
    }
  }
  return null;
}

num? _firstNum(List<Map<String, dynamic>> maps, List<String> keys) {
  for (final map in maps) {
    for (final key in keys) {
      final value = map[key];
      if (value is num) return value;
      if (value is String) {
        final cleaned = value.replaceAll(RegExp(r'[^0-9.\-]'), '');
        if (cleaned.isEmpty) continue;
        final parsed = num.tryParse(cleaned);
        if (parsed != null) return parsed;
      }
    }
  }
  return null;
}

bool? _firstBool(List<Map<String, dynamic>> maps, List<String> keys) {
  for (final map in maps) {
    for (final key in keys) {
      final value = map[key];
      if (value is bool) return value;
      if (value is String) {
        final text = value.toLowerCase();
        if (text == 'true') return true;
        if (text == 'false') return false;
      }
    }
  }
  return null;
}
