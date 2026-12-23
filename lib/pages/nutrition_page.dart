import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/fitness_plan.dart';
import '../theme/app_theme.dart';
import '../widgets/forma_bottom_nav.dart';

/// ============================================================
/// FORMA AI - Nutrition Page
/// ============================================================
/// صفحة التغذية.
///
/// تحتوي على:
/// - Daily Target
/// - Calories Progress
/// - Macros
/// - Meal Timeline
/// - Breakfast
/// - Snack
/// - Lunch
/// - Pre-Workout
/// - Bottom Navigation
/// - Dark / Light Mode
/// - Arabic / English
/// - RTL / LTR
/// ============================================================

class NutritionPage extends StatefulWidget {
  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;

  const NutritionPage({super.key, this.onLocaleChanged, this.onThemeChanged});

  @override
  State<NutritionPage> createState() => _NutritionPageState();
}

/// ============================================================
/// Nutrition State
/// ============================================================

class _NutritionPageState extends State<NutritionPage> {
  static const Color neonGreen = FormaColors.primary;

  /// Plan returned by POST /api/v1/rec/recommend.
  FitnessPlan? _plan;

  @override
  void initState() {
    super.initState();
    _loadPlan();
  }

  Future<void> _loadPlan() async {
    final planMap = await ApiService.ensurePlan();
    if (!mounted || planMap == null) return;
    setState(() {
      _plan = FitnessPlan.fromMap(planMap);
    });
  }

  String _todayLabel(bool isArabic) {
    final now = DateTime.now();
    const enDays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const arDays = [
      'الاتنين',
      'التلات',
      'الأربع',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    const enMonths = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    const arMonths = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    return isArabic
        ? '${arDays[now.weekday - 1]}، ${now.day} ${arMonths[now.month - 1]}'
        : '${enDays[now.weekday - 1]}, ${enMonths[now.month - 1]} ${now.day}';
  }

  /// Smart food swaps from the backend for one meal's foods.
  Future<void> _showFoodSwaps(NutritionMeal meal, bool isArabic) async {
    final foods = meal.foods.where((f) => f.foodId > 0).toList();
    if (foods.isEmpty) return;
    final food = await showDialog<NutritionFood>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(isArabic ? 'استبدل إيه؟' : 'Swap which food?'),
        children: [
          for (final item in foods)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(item),
              child: Text(item.displayName(isArabic)),
            ),
        ],
      ),
    );
    if (food == null || !mounted) return;
    final result = await ApiService.findFoodReplacements(
      foodId: food.foodId,
      quantityG: food.servingWeightG > 0
          ? food.servingWeightG * (food.quantity > 0 ? food.quantity : 1)
          : null,
      mealName: meal.name,
    );
    if (!mounted) return;
    final data = result.data;
    final alternatives = (result.success && data is Map)
        ? (data['alternatives'] as List? ?? const [])
        : const [];
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          isArabic
              ? 'بدائل ${food.displayName(true)}'
              : 'Swaps for ${food.displayName(false)}',
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: alternatives.isEmpty
              ? Text(
                  result.success
                      ? (isArabic
                            ? 'مفيش بدائل مناسبة من السيرفر.'
                            : 'No suitable swaps from the server.')
                      : result.message,
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final raw in alternatives.whereType<Map>())
                      ListTile(
                        dense: true,
                        title: Text(
                          isArabic &&
                                  (raw['name_arabic'] ?? '')
                                      .toString()
                                      .isNotEmpty
                              ? raw['name_arabic'].toString()
                              : (raw['name'] ?? '').toString(),
                        ),
                        subtitle: Text(
                          '${(raw['calories'] as num?)?.round() ?? '--'} kcal'
                          ' • P ${(raw['protein_g'] as num?)?.round() ?? '--'}g'
                          ' • ${raw['quantity_g'] ?? ''}g',
                        ),
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(isArabic ? 'تمام' : 'OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    final backgroundColor = isDark
        ? const Color(0xFF070D18)
        : const Color(0xFFF4F7FA);

    final cardColor = isDark ? const Color(0xFF0E1728) : Colors.white;

    final secondaryTextColor = isDark
        ? Colors.white54
        : const Color(0xFF5B6B82);

    final primaryTextColor = isDark ? Colors.white : const Color(0xFF0C1A2E);

    final borderColor = isDark
        ? const Color(0xFF1A2947)
        : const Color(0xFFDCE4EE);

    final plan = _plan;
    final targetCalories = plan?.caloriesTarget ?? 0;
    final actualCalories = plan?.actualCalories ?? 0;
    final proteinTarget = plan?.proteinG ?? 0;
    final carbsTarget = plan?.carbsG ?? 0;
    final fatTarget = plan?.fatG ?? 0;
    final proteinActual = plan?.actualProteinG ?? 0;
    final carbsActual = plan?.actualCarbsG ?? 0;
    final fatActual = plan?.actualFatG ?? 0;
    final meals = plan?.nutritionMeals ?? <NutritionMeal>[];

    double progress(double actual, double target) {
      if (actual <= 0 || target <= 0) return 0;
      return (actual / target).clamp(0.0, 1.0).toDouble();
    }

    return Scaffold(
      backgroundColor: backgroundColor,

      // ========================================================
      // Bottom Navigation
      // ========================================================
      bottomNavigationBar: FormaBottomNavBar(
        currentIndex: FormaBottomNavBar.nutritionIndex,
        onLocaleChanged: widget.onLocaleChanged,
        onThemeChanged: widget.onThemeChanged,
      ),
      floatingActionButton: AiCoachFab(
        onLocaleChanged: widget.onLocaleChanged,
        onThemeChanged: widget.onThemeChanged,
      ),

      // ========================================================
      // Body
      // ========================================================
      body: FormaBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),

            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 120),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  // ==================================================
                  // DATE
                  // ==================================================

                  FormaPageHeader(
                    eyebrow: _todayLabel(isArabic),
                    title: isArabic ? 'التغذية' : 'Nutrition',
                    subtitle: isArabic
                        ? 'هدفك اليومي ووجبات الخطة من الموديل.'
                        : 'Your daily target and model meal plan.',
                  ),

                  const SizedBox(height: 22),

                  // ==================================================
                  // DAILY TARGET
                  // ==================================================
                  _DailyTargetCard(
                    isDark: isDark,

                    isArabic: isArabic,

                    primaryTextColor: primaryTextColor,

                    secondaryTextColor: secondaryTextColor,

                    targetCalories: targetCalories,

                    actualCalories: actualCalories,
                  ),

                  const SizedBox(height: 16),

                  // ==================================================
                  // MACROS
                  // ==================================================
                  Row(
                    children: [
                      Expanded(
                        child: _NutritionMacroCard(
                          title: isArabic ? 'بروتين' : 'PROTEIN',
                          value: plan == null
                              ? '--'
                              : '${proteinActual.round()}g',
                          goal: proteinTarget <= 0
                              ? (isArabic ? 'الهدف: --' : 'Goal: --')
                              : isArabic
                              ? 'الهدف: ${proteinTarget.round()}g'
                              : 'Goal: ${proteinTarget.round()}g',
                          progress: progress(proteinActual, proteinTarget),
                          color: neonGreen,
                          cardColor: cardColor,
                          primaryTextColor: primaryTextColor,
                          secondaryTextColor: secondaryTextColor,
                        ),
                      ),

                      const SizedBox(width: 12),

                      Expanded(
                        child: _NutritionMacroCard(
                          title: isArabic ? 'كربوهيدرات' : 'CARBS',
                          value: plan == null
                              ? '--'
                              : '${carbsActual.round()}g',
                          goal: carbsTarget <= 0
                              ? (isArabic ? 'الهدف: --' : 'Goal: --')
                              : isArabic
                              ? 'الهدف: ${carbsTarget.round()}g'
                              : 'Goal: ${carbsTarget.round()}g',
                          progress: progress(carbsActual, carbsTarget),
                          color: const Color(0xFFF2B04A),
                          cardColor: cardColor,
                          primaryTextColor: primaryTextColor,
                          secondaryTextColor: secondaryTextColor,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: _NutritionMacroCard(
                          title: isArabic ? 'دهون' : 'FAT',
                          value: plan == null ? '--' : '${fatActual.round()}g',
                          goal: fatTarget <= 0
                              ? (isArabic ? 'الهدف: --' : 'Goal: --')
                              : isArabic
                              ? 'الهدف: ${fatTarget.round()}g'
                              : 'Goal: ${fatTarget.round()}g',
                          progress: progress(fatActual, fatTarget),
                          color: const Color(0xFFFF7A66),
                          cardColor: cardColor,
                          primaryTextColor: primaryTextColor,
                          secondaryTextColor: secondaryTextColor,
                        ),
                      ),

                      const SizedBox(width: 12),

                      Expanded(
                        child: _NutritionMacroCard(
                          title: isArabic ? 'الميزانية' : 'BUDGET',
                          value: plan == null || !plan.hasBudgetData
                              ? '--'
                              : plan.budgetFeasible
                              ? (isArabic ? 'مناسب' : 'OK')
                              : (isArabic ? 'مرتفع' : 'HIGH'),
                          goal: plan == null || !plan.hasBudgetData
                              ? (isArabic ? 'التكلفة: --' : 'Cost: --')
                              : isArabic
                              ? 'التكلفة: ${plan.actualDailyCost.round()} ج.م'
                              : 'Cost: ${plan.actualDailyCost.round()} EGP',
                          progress:
                              plan != null &&
                                  plan.hasBudgetData &&
                                  plan.budgetFeasible
                              ? 1
                              : 0,
                          color: const Color(0xFF4FA8E0),
                          cardColor: cardColor,
                          primaryTextColor: primaryTextColor,
                          secondaryTextColor: secondaryTextColor,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 26),

                  // ==================================================
                  // MEAL TIMELINE
                  // ==================================================
                  FormaSectionTitle(
                    eyebrow: isArabic ? 'الخطة' : 'Plan',
                    title: isArabic ? 'جدول الوجبات' : 'Meal Timeline',
                    subtitle: meals.isEmpty
                        ? null
                        : (isArabic
                              ? '${meals.length} وجبات من خطة الموديل'
                              : '${meals.length} meals from the model plan'),
                  ),

                  const SizedBox(height: 16),

                  // ==================================================
                  // MEALS RETURNED BY THE MODEL
                  // ==================================================
                  if (meals.isEmpty)
                    FormaCard(
                      child: Row(
                        children: [
                          const FormaIconBadge(
                            icon: Icons.restaurant_menu_rounded,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              isArabic
                                  ? 'لا توجد وجبات في الخطة الحالية. ولّد الخطة عشان الوجبات تظهر هنا.'
                                  : 'No meals in the current plan yet. Generate your plan and meals will appear here.',
                              style: TextStyle(
                                color: secondaryTextColor,
                                fontSize: 13,
                                height: 1.45,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...List.generate(meals.length, (index) {
                      final meal = meals[index];
                      final slot = <String>[
                        '${index + 1}',
                        isArabic ? 'وجبة' : 'MEAL',
                      ];

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _MealItem(
                              time: slot[0],
                              period: slot[1],
                              title: meal.localizedName(isArabic),
                              calories: '${meal.calories.round()} kcal',
                              description: meal.description(isArabic),
                              image: '',
                              isDark: isDark,
                              isArabic: isArabic,
                              borderColor: borderColor,
                              primaryTextColor: primaryTextColor,
                              secondaryTextColor: secondaryTextColor,
                              active: true,
                            ),
                            if (meal.foods.any((f) => f.foodId > 0))
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: TextButton.icon(
                                  onPressed: () =>
                                      _showFoodSwaps(meal, isArabic),
                                  icon: const Icon(Icons.swap_horiz, size: 18),
                                  label: Text(
                                    isArabic
                                        ? 'بدائل ذكية للأكل'
                                        : 'Smart food swaps',
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    }),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ============================================================
/// Daily Target Card
/// ============================================================

class _DailyTargetCard extends StatelessWidget {
  final bool isDark;
  final bool isArabic;
  final Color primaryTextColor;
  final Color secondaryTextColor;
  final int targetCalories;
  final double actualCalories;

  const _DailyTargetCard({
    required this.isDark,
    required this.isArabic,
    required this.primaryTextColor,
    required this.secondaryTextColor,
    required this.targetCalories,
    required this.actualCalories,
  });

  @override
  Widget build(BuildContext context) {
    final progress = targetCalories > 0 && actualCalories > 0
        ? (actualCalories / targetCalories).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final percent = (progress * 100).round();

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        gradient: FormaColors.heroGradient,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: FormaColors.darkBorder),
      ),

      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isArabic ? 'الهدف اليومي' : 'Daily target',

                  textDirection: isArabic
                      ? TextDirection.rtl
                      : TextDirection.ltr,

                  style: const TextStyle(
                    color: Color(0xFFC4D2E4),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

              Text(
                targetCalories > 0 ? '$percent% reached' : '--',

                style: const TextStyle(
                  color: FormaColors.primary,

                  fontSize: 13,

                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          ClipRRect(
            borderRadius: BorderRadius.circular(10),

            child: LinearProgressIndicator(
              value: progress,

              minHeight: 10,

              backgroundColor: Colors.white.withValues(alpha: 0.16),

              valueColor: const AlwaysStoppedAnimation<Color>(
                FormaColors.primary,
              ),
            ),
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: Text(
                  '0',

                  style: const TextStyle(
                    color: Color(0xFF93A4BC),
                    fontSize: 10,
                  ),
                ),
              ),

              Text(
                actualCalories > 0 ? '${actualCalories.round()} kcal' : '--',

                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),

              Expanded(
                child: Text(
                  targetCalories > 0 ? '$targetCalories' : '--',

                  textAlign: TextAlign.end,

                  style: const TextStyle(
                    color: Color(0xFF93A4BC),
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// ============================================================
/// Nutrition Macro Card
/// ============================================================

class _NutritionMacroCard extends StatelessWidget {
  final String title;
  final String value;
  final String goal;
  final double progress;
  final Color color;

  final Color cardColor;
  final Color primaryTextColor;
  final Color secondaryTextColor;

  const _NutritionMacroCard({
    required this.title,
    required this.value,
    required this.goal,
    required this.progress,
    required this.color,
    required this.cardColor,
    required this.primaryTextColor,
    required this.secondaryTextColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 96,

      padding: const EdgeInsets.all(15),

      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,

                  style: TextStyle(
                    color: secondaryTextColor,

                    fontSize: 10,

                    fontWeight: FontWeight.w800,

                    letterSpacing: 0.8,
                  ),
                ),
              ),

              Text(
                value,

                textDirection: TextDirection.ltr,

                style: TextStyle(
                  color: color,

                  fontSize: 16,

                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          ClipRRect(
            borderRadius: BorderRadius.circular(8),

            child: LinearProgressIndicator(
              value: progress,

              minHeight: 4,

              backgroundColor: Theme.of(
                context,
              ).colorScheme.outline.withValues(alpha: 0.55),

              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),

          const SizedBox(height: 7),

          Text(goal, style: TextStyle(color: secondaryTextColor, fontSize: 9)),
        ],
      ),
    );
  }
}

/// ============================================================
/// Meal Item
/// ============================================================

class _MealItem extends StatelessWidget {
  final String time;
  final String period;

  final String title;
  final String calories;
  final String description;

  final String image;

  final bool isDark;
  final bool isArabic;
  final bool active;

  final Color borderColor;
  final Color primaryTextColor;
  final Color secondaryTextColor;

  const _MealItem({
    required this.time,
    required this.period,
    required this.title,
    required this.calories,
    required this.description,
    required this.image,
    required this.isDark,
    required this.isArabic,
    required this.active,
    required this.borderColor,
    required this.primaryTextColor,
    required this.secondaryTextColor,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 82,

      child: Row(
        children: [
          SizedBox(
            width: 70,

            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,

              children: [
                Text(
                  time,

                  textDirection: TextDirection.ltr,

                  style: TextStyle(color: secondaryTextColor, fontSize: 9),
                ),

                const SizedBox(height: 6),

                Text(
                  period,

                  textDirection: TextDirection.ltr,

                  style: TextStyle(color: secondaryTextColor, fontSize: 9),
                ),
              ],
            ),
          ),

          SizedBox(
            width: 14,

            child: Column(
              children: [
                const SizedBox(height: 18),

                Container(
                  width: 10,

                  height: 10,

                  decoration: BoxDecoration(
                    color: active ? FormaColors.accent : Colors.white12,

                    shape: BoxShape.circle,
                  ),
                ),

                Expanded(child: Container(width: 1, color: borderColor)),
              ],
            ),
          ),

          const SizedBox(width: 8),

          Expanded(
            child: Container(
              height: 82,

              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0E1728) : Colors.white,

                borderRadius: BorderRadius.circular(18),

                border: Border.all(
                  color: active ? const Color(0xFF22314F) : borderColor,
                ),
              ),

              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),

                child: Row(
                  children: [
                    SizedBox(
                      width: 72,

                      height: double.infinity,

                      child: image.isEmpty
                          ? Container(
                              color: FormaColors.darkSurfaceMuted,

                              child: const Center(
                                child: Icon(
                                  Icons.restaurant,

                                  color: FormaColors.accent,

                                  size: 25,
                                ),
                              ),
                            )
                          : Image.asset(
                              image,

                              fit: BoxFit.cover,

                              errorBuilder: (context, error, stack) {
                                return Container(
                                  color: FormaColors.darkSurfaceMuted,

                                  child: const Center(
                                    child: Icon(
                                      Icons.restaurant,

                                      color: Color(0xFFB7E04A),

                                      size: 25,
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),

                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,

                          vertical: 10,
                        ),

                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,

                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    title,

                                    textDirection: isArabic
                                        ? TextDirection.rtl
                                        : TextDirection.ltr,

                                    maxLines: 1,

                                    overflow: TextOverflow.ellipsis,

                                    style: TextStyle(
                                      color: primaryTextColor,

                                      fontSize: 13,

                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),

                                Text(
                                  calories,

                                  textDirection: TextDirection.ltr,

                                  style: TextStyle(
                                    color: isDark
                                        ? FormaColors.primary
                                        : FormaColors.primaryDark,

                                    fontSize: 11,

                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 6),

                            Text(
                              description,

                              textDirection: isArabic
                                  ? TextDirection.rtl
                                  : TextDirection.ltr,

                              maxLines: 2,

                              overflow: TextOverflow.ellipsis,

                              style: TextStyle(
                                color: secondaryTextColor,

                                fontSize: 11,

                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
