import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/fitness_plan.dart';
import 'dashboard_page.dart';
import 'workout_page.dart';
import 'store_page.dart';
import 'user_info.dart';

/// ============================================================
/// FIT PRO - Nutrition Page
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

  const NutritionPage({
    super.key,
    this.onLocaleChanged,
    this.onThemeChanged,
  });

  @override
  State<NutritionPage> createState() =>
      _NutritionPageState();
}

/// ============================================================
/// Nutrition State
/// ============================================================

class _NutritionPageState
    extends State<NutritionPage> {
  static const Color neonGreen =
  Color(0xFF72FF00);

  // Nutrition is always selected on this page.
  int _selectedIndex = 2;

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

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    final isArabic =
        Localizations.localeOf(context)
            .languageCode ==
            'ar';

    final backgroundColor = isDark
        ? const Color(0xFF080908)
        : const Color(0xFFF5F8F5);

    final cardColor = isDark
        ? const Color(0xFF191A19)
        : Colors.white;

    final secondaryTextColor = isDark
        ? Colors.white54
        : const Color(0xFF68756C);

    final primaryTextColor = isDark
        ? Colors.white
        : const Color(0xFF111111);

    final borderColor = isDark
        ? const Color(0xFF303530)
        : const Color(0xFFDCE5DD);

    final plan = _plan;
    final targetCalories = plan?.caloriesTarget ?? 2200;
    final actualCalories = plan?.actualCalories ?? 0;
    final proteinTarget = plan?.proteinG ?? 160;
    final carbsTarget = plan?.carbsG ?? 220;
    final fatTarget = plan?.fatG ?? 73;
    final proteinActual = plan?.actualProteinG ?? 0;
    final carbsActual = plan?.actualCarbsG ?? 0;
    final fatActual = plan?.actualFatG ?? 0;
    final meals = plan?.nutritionMeals ?? <NutritionMeal>[];

    double progress(double actual, double target) {
      if (actual <= 0 || target <= 0) return 0;
      return (actual / target).clamp(0.0, 1.0).toDouble();
    }

    return Scaffold(
      backgroundColor:
      backgroundColor,

      // ========================================================
      // Bottom Navigation
      // ========================================================

      bottomNavigationBar:
      _NutritionBottomNavigation(
        selectedIndex:
        _selectedIndex,

        isArabic:
        isArabic,

        isDark:
        isDark,

        secondaryTextColor:
        secondaryTextColor,

        // ======================================================
        // HOME
        // ======================================================

        onHomePressed: () {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  DashboardPage(
                    onLocaleChanged:
                    widget.onLocaleChanged,

                    onThemeChanged:
                    widget.onThemeChanged,
                  ),
            ),
          );
        },

        // ======================================================
        // TRAIN
        // ======================================================

        onTrainPressed: () {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  WorkoutPage(
                    onLocaleChanged:
                    widget.onLocaleChanged,

                    onThemeChanged:
                    widget.onThemeChanged,
                  ),
            ),
          );
        },

        // ======================================================
        // NUTRITION
        // ======================================================

        onNutritionPressed: () {
          // بالفعل داخل صفحة Nutrition.
          // لا نعمل Navigation مرة أخرى.
          setState(() {
            _selectedIndex = 2;
          });
        },

        // ======================================================
        // STORE
        // ======================================================

        onStorePressed: () {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  StorePage(
                    onLocaleChanged:
                    widget.onLocaleChanged,

                    onThemeChanged:
                    widget.onThemeChanged,
                  ),
            ),
          );
        },

        // ======================================================
        // PROFILE
        // ======================================================

        onProfilePressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => UserInfoPage(
                onLocaleChanged: widget.onLocaleChanged,
                onThemeChanged: widget.onThemeChanged,
              ),
            ),
          );
        },
      ),

      // ========================================================
      // Body
      // ========================================================

      body: SafeArea(
        child:
        SingleChildScrollView(
          physics:
          const BouncingScrollPhysics(),

          child: Padding(
            padding:
            const EdgeInsets.fromLTRB(
              20,
              18,
              20,
              28,
            ),

            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,

              children: [
                // ==================================================
                // DATE
                // ==================================================

                Text(
                  isArabic
                      ? 'الخميس، ٧ أغسطس'
                      : 'Thursday, Aug 7',

                  textDirection:
                  isArabic
                      ? TextDirection.rtl
                      : TextDirection.ltr,

                  style: TextStyle(
                    color:
                    secondaryTextColor,

                    fontSize: 12,
                  ),
                ),

                const SizedBox(
                  height: 26,
                ),

                // ==================================================
                // DAILY TARGET
                // ==================================================

                _DailyTargetCard(
                  isDark:
                  isDark,

                  isArabic:
                  isArabic,

                  primaryTextColor:
                  primaryTextColor,

                  secondaryTextColor:
                  secondaryTextColor,

                  targetCalories:
                  targetCalories,

                  actualCalories:
                  actualCalories,
                ),

                const SizedBox(
                  height: 16,
                ),

                // ==================================================
                // MACROS
                // ==================================================

                Row(
                  children: [
                    Expanded(
                      child: _NutritionMacroCard(
                        title: isArabic ? 'بروتين' : 'PROTEIN',
                        value: '${proteinActual.round()}g',
                        goal: isArabic
                            ? 'الهدف: ${proteinTarget.round()}g'
                            : 'Goal: ${proteinTarget.round()}g',
                        progress:
                            progress(proteinActual, proteinTarget),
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
                        value: '${carbsActual.round()}g',
                        goal: isArabic
                            ? 'الهدف: ${carbsTarget.round()}g'
                            : 'Goal: ${carbsTarget.round()}g',
                        progress: progress(carbsActual, carbsTarget),
                        color: const Color(0xFFFFA21A),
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
                        value: '${fatActual.round()}g',
                        goal: isArabic
                            ? 'الهدف: ${fatTarget.round()}g'
                            : 'Goal: ${fatTarget.round()}g',
                        progress: progress(fatActual, fatTarget),
                        color: const Color(0xFFFF684D),
                        cardColor: cardColor,
                        primaryTextColor: primaryTextColor,
                        secondaryTextColor: secondaryTextColor,
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: _NutritionMacroCard(
                        title: isArabic ? 'الميزانية' : 'BUDGET',
                        value: plan?.budgetFeasible == true
                            ? (isArabic ? 'مناسب' : 'OK')
                            : (isArabic ? 'مرتفع' : 'HIGH'),
                        goal: isArabic
                            ? 'ال تكلفة: ${plan?.actualDailyCost.round() ?? 0} ج.م'
                            : 'Cost: ${plan?.actualDailyCost.round() ?? 0} EGP',
                        progress: plan?.budgetFeasible == true ? 1 : 0.6,
                        color: const Color(0xFF38BFFF),
                        cardColor: cardColor,
                        primaryTextColor: primaryTextColor,
                        secondaryTextColor: secondaryTextColor,
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 26,
                ),

                // ==================================================
                // MEAL TIMELINE
                // ==================================================

                Text(
                  isArabic
                      ? 'جدول الوجبات'
                      : 'Meal Timeline',

                  textDirection:
                  isArabic
                      ? TextDirection.rtl
                      : TextDirection.ltr,

                  style: TextStyle(
                    color:
                    primaryTextColor,

                    fontSize: 17,

                    fontWeight:
                    FontWeight.w900,
                  ),
                ),

                const SizedBox(
                  height: 16,
                ),

                // ==================================================
                // MEALS RETURNED BY THE MODEL
                // ==================================================

                if (meals.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      isArabic
                          ? 'لا توجد وجبات في الخطة الحالية.'
                          : 'No meals in the current plan yet.',
                      style: TextStyle(
                        color: secondaryTextColor,
                        fontSize: 12,
                      ),
                    ),
                  )
                else
                  ...List.generate(meals.length, (index) {
                    final meal = meals[index];
                    final slots = <List<String>>[
                      ['7:30', 'AM'],
                      ['10:00', 'AM'],
                      ['1:00', 'PM'],
                      ['4:30', 'PM'],
                    ];
                    final slot = slots[index % slots.length];

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _MealItem(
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
                    );
                  }),

                const SizedBox(
                  height: 20,
                ),
              ],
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

class _DailyTargetCard
    extends StatelessWidget {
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
    final progress =
        targetCalories > 0 && actualCalories > 0
            ? (actualCalories / targetCalories)
                .clamp(0.0, 1.0)
                .toDouble()
            : 0.0;
    final percent = (progress * 100).round();

    return Container(
      width:
      double.infinity,

      padding:
      const EdgeInsets.all(20),

      decoration:
      BoxDecoration(
        color: isDark
            ? const Color(0xFF191A19)
            : Colors.white,

        borderRadius:
        BorderRadius.circular(22),
      ),

      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isArabic
                      ? 'الهدف اليومي'
                      : 'Daily target',

                  textDirection:
                  isArabic
                      ? TextDirection.rtl
                      : TextDirection.ltr,

                  style: TextStyle(
                    color:
                    secondaryTextColor,

                    fontSize: 13,
                  ),
                ),
              ),

              Text(
                '$percent% reached',

                style:
                const TextStyle(
                  color:
                  Color(0xFF72FF00),

                  fontSize: 13,

                  fontWeight:
                  FontWeight.w900,
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 15,
          ),

          ClipRRect(
            borderRadius:
            BorderRadius.circular(10),

            child:
            LinearProgressIndicator(
              value: progress,

              minHeight: 10,

              backgroundColor:
              isDark
                  ? const Color(
                0xFF303130,
              )
                  : const Color(
                0xFFDDE5DE,
              ),

              valueColor:
              const AlwaysStoppedAnimation<
                  Color>(
                Color(0xFF72FF00),
              ),
            ),
          ),

          const SizedBox(
            height: 10,
          ),

          Row(
            children: [
              Expanded(
                child: Text(
                  '0',

                  style:
                  TextStyle(
                    color:
                    secondaryTextColor,

                    fontSize: 10,
                  ),
                ),
              ),

              Text(
                '${actualCalories.round()} kcal',

                style:
                TextStyle(
                  color:
                  primaryTextColor,

                  fontSize: 11,

                  fontWeight:
                  FontWeight.w900,
                ),
              ),

              Expanded(
                child: Text(
                  '$targetCalories',

                  textAlign:
                  TextAlign.end,

                  style:
                  TextStyle(
                    color:
                    secondaryTextColor,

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

class _NutritionMacroCard
    extends StatelessWidget {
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
      height: 90,

      padding:
      const EdgeInsets.all(15),

      decoration:
      BoxDecoration(
        color:
        cardColor,

        borderRadius:
        BorderRadius.circular(18),
      ),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,

                  style:
                  TextStyle(
                    color:
                    secondaryTextColor,

                    fontSize: 10,

                    fontWeight:
                    FontWeight.w800,

                    letterSpacing:
                    0.8,
                  ),
                ),
              ),

              Text(
                value,

                textDirection:
                TextDirection.ltr,

                style:
                TextStyle(
                  color:
                  color,

                  fontSize: 16,

                  fontWeight:
                  FontWeight.w900,
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 10,
          ),

          ClipRRect(
            borderRadius:
            BorderRadius.circular(8),

            child:
            LinearProgressIndicator(
              value:
              progress,

              minHeight:
              4,

              backgroundColor:
              Colors.black.withValues(
                alpha: 0.15,
              ),

              valueColor:
              AlwaysStoppedAnimation<
                  Color>(
                color,
              ),
            ),
          ),

          const SizedBox(
            height: 7,
          ),

          Text(
            goal,

            style:
            TextStyle(
              color:
              secondaryTextColor,

              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }
}

/// ============================================================
/// Meal Item
/// ============================================================

class _MealItem
    extends StatelessWidget {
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
      height:
      82,

      child: Row(
        children: [
          SizedBox(
            width:
            70,

            child: Column(
              mainAxisAlignment:
              MainAxisAlignment.center,

              children: [
                Text(
                  time,

                  textDirection:
                  TextDirection.ltr,

                  style:
                  TextStyle(
                    color:
                    secondaryTextColor,

                    fontSize: 9,
                  ),
                ),

                const SizedBox(
                  height: 6,
                ),

                Text(
                  period,

                  textDirection:
                  TextDirection.ltr,

                  style:
                  TextStyle(
                    color:
                    secondaryTextColor,

                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),

          SizedBox(
            width:
            14,

            child: Column(
              children: [
                const SizedBox(
                  height: 18,
                ),

                Container(
                  width:
                  10,

                  height:
                  10,

                  decoration:
                  BoxDecoration(
                    color: active
                        ? const Color(
                      0xFF72FF00,
                    )
                        : Colors.white12,

                    shape:
                    BoxShape.circle,
                  ),
                ),

                Expanded(
                  child:
                  Container(
                    width:
                    1,

                    color:
                    Colors.white10,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(
            width: 8,
          ),

          Expanded(
            child: Container(
              height:
              82,

              decoration:
              BoxDecoration(
                color: isDark
                    ? const Color(
                  0xFF191A19,
                )
                    : Colors.white,

                borderRadius:
                BorderRadius.circular(
                  18,
                ),

                border:
                Border.all(
                  color: active
                      ? const Color(
                    0xFF273D20,
                  )
                      : borderColor,
                ),
              ),

              child: ClipRRect(
                borderRadius:
                BorderRadius.circular(
                  18,
                ),

                child: Row(
                  children: [
                    SizedBox(
                      width:
                      72,

                      height:
                      double.infinity,

                      child:
                      image.isEmpty
                          ? Container(
                        color:
                        const Color(
                          0xFF252925,
                        ),

                        child:
                        const Center(
                          child:
                          Icon(
                            Icons.restaurant,

                            color:
                            Color(
                              0xFF72FF00,
                            ),

                            size:
                            25,
                          ),
                        ),
                      )
                          : Image.asset(
                        image,

                        fit:
                        BoxFit.cover,

                        errorBuilder:
                            (
                            context,
                            error,
                            stack,
                            ) {
                          return Container(
                            color:
                            const Color(
                              0xFF252925,
                            ),

                            child:
                            const Center(
                              child:
                              Icon(
                                Icons.restaurant,

                                color:
                                Color(
                                  0xFF72FF00,
                                ),

                                size:
                                25,
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    Expanded(
                      child:
                      Padding(
                        padding:
                        const EdgeInsets
                            .symmetric(
                          horizontal:
                          13,

                          vertical:
                          10,
                        ),

                        child:
                        Column(
                          crossAxisAlignment:
                          CrossAxisAlignment
                              .start,

                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child:
                                  Text(
                                    title,

                                    textDirection:
                                    isArabic
                                        ? TextDirection.rtl
                                        : TextDirection.ltr,

                                    maxLines:
                                    1,

                                    overflow:
                                    TextOverflow
                                        .ellipsis,

                                    style:
                                    TextStyle(
                                      color:
                                      primaryTextColor,

                                      fontSize:
                                      13,

                                      fontWeight:
                                      FontWeight.w900,
                                    ),
                                  ),
                                ),

                                Text(
                                  calories,

                                  textDirection:
                                  TextDirection
                                      .ltr,

                                  style:
                                  TextStyle(
                                    color: active
                                        ? const Color(
                                      0xFF72FF00,
                                    )
                                        : const Color(
                                      0xFF3D7E27,
                                    ),

                                    fontSize:
                                    11,

                                    fontWeight:
                                    FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(
                              height: 6,
                            ),

                            Text(
                              description,

                              textDirection:
                              isArabic
                                  ? TextDirection.rtl
                                  : TextDirection.ltr,

                              maxLines:
                              2,

                              overflow:
                              TextOverflow
                                  .ellipsis,

                              style:
                              TextStyle(
                                color:
                                secondaryTextColor,

                                fontSize:
                                9,

                                height:
                                1.3,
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

/// ============================================================
/// Nutrition Bottom Navigation
/// ============================================================

class _NutritionBottomNavigation
    extends StatelessWidget {
  final int selectedIndex;

  final bool isArabic;
  final bool isDark;

  final Color secondaryTextColor;

  final VoidCallback onHomePressed;
  final VoidCallback onTrainPressed;
  final VoidCallback onNutritionPressed;
  final VoidCallback onStorePressed;
  final VoidCallback onProfilePressed;

  const _NutritionBottomNavigation({
    required this.selectedIndex,
    required this.isArabic,
    required this.isDark,
    required this.secondaryTextColor,
    required this.onHomePressed,
    required this.onTrainPressed,
    required this.onNutritionPressed,
    required this.onStorePressed,
    required this.onProfilePressed,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      (
      Icons.home_outlined,
      Icons.home,
      'Home',
      'الرئيسية',
      onHomePressed,
      ),
      (
      Icons.fitness_center_outlined,
      Icons.fitness_center,
      'Train',
      'التمرين',
      onTrainPressed,
      ),
      (
      Icons.restaurant_outlined,
      Icons.restaurant,
      'Nutrition',
      'التغذية',
      onNutritionPressed,
      ),
      (
      Icons.shopping_bag_outlined,
      Icons.shopping_bag,
      'Store',
      'المتجر',
      onStorePressed,
      ),
      (
      Icons.person_outline,
      Icons.person,
      'Profile',
      'الحساب',
      onProfilePressed,
      ),
    ];

    return Container(
      decoration:
      BoxDecoration(
        color: isDark
            ? const Color(
          0xFF0B0C0B,
        )
            : Colors.white,

        border:
        Border(
          top:
          BorderSide(
            color: isDark
                ? const Color(
              0xFF222322,
            )
                : const Color(
              0xFFDCE4DD,
            ),
          ),
        ),
      ),

      child: SafeArea(
        child: Padding(
          padding:
          const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 7,
          ),

          child: Row(
            children:
            List.generate(
              items.length,
                  (index) {
                final selected =
                    selectedIndex ==
                        index;

                final item =
                items[index];

                return Expanded(
                  child:
                  GestureDetector(
                    onTap:
                    item.$5,

                    child: Column(
                      mainAxisSize:
                      MainAxisSize.min,

                      children: [
                        Icon(
                          selected
                              ? item.$2
                              : item.$1,

                          color: selected
                              ? const Color(
                            0xFF72FF00,
                          )
                              : secondaryTextColor,

                          size: 22,
                        ),

                        const SizedBox(
                          height: 4,
                        ),

                        Text(
                          isArabic
                              ? item.$4
                              : item.$3,

                          textDirection:
                          isArabic
                              ? TextDirection.rtl
                              : TextDirection.ltr,

                          style:
                          TextStyle(
                            color: selected
                                ? const Color(
                              0xFF72FF00,
                            )
                                : secondaryTextColor,

                            fontSize: 9,

                            fontWeight:
                            selected
                                ? FontWeight.w800
                                : FontWeight.w500,
                          ),
                        ),

                        const SizedBox(
                          height: 3,
                        ),

                        AnimatedContainer(
                          duration:
                          const Duration(
                            milliseconds:
                            200,
                          ),

                          width:
                          selected
                              ? 4
                              : 0,

                          height:
                          selected
                              ? 4
                              : 0,

                          decoration:
                          const BoxDecoration(
                            color:
                            Color(
                              0xFF72FF00,
                            ),

                            shape:
                            BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}