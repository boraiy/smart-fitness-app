import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/fitness_plan.dart';
import 'login_page.dart';
import 'workout_page.dart';
import 'nutrition_page.dart';
import 'ai_coach_page.dart';
import 'store_page.dart';
import 'user_info.dart';
import 'model_inputs_page.dart';

/// ============================================================
/// FIT PRO - Dashboard Page
/// ============================================================
/// الصفحة الرئيسية بعد تسجيل الدخول.
///
/// تدعم:
/// - Dark Mode / Light Mode
/// - العربية / الإنجليزية
/// - RTL للنصوص
/// - Responsive Design
/// - Bottom Navigation
/// - Calories
/// - Macros
/// - Today's Workout
/// - Water Intake
/// - AI Coach
/// - فتح صفحة Workout من Train
/// - فتح صفحة Workout من زر Play
/// - فتح صفحة Nutrition من Nutrition
/// - فتح صفحة AI Coach من AI Coach Card
/// - فتح صفحة Store من Store
/// ============================================================

class DashboardPage extends StatefulWidget {
  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;

  const DashboardPage({
    super.key,
    this.onLocaleChanged,
    this.onThemeChanged,
  });

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

/// ============================================================
/// Dashboard State
/// ============================================================

class _DashboardPageState extends State<DashboardPage> {
  // ==========================================================
  // Main Color
  // ==========================================================

  static const Color neonGreen = Color(0xFF72FF00);

  // ==========================================================
  // Bottom Navigation
  // ==========================================================

  int _selectedIndex = 0;

  // ==========================================================
  // Water
  // ==========================================================

  int _waterCups = 6;

  static const int _totalCups = 8;

  // ==========================================================
  // Signed-in User
  // ==========================================================

  String _userName = 'Athlete';

  // ==========================================================
  // Model plan
  // ==========================================================

  FitnessPlan? _plan;
  bool _isRefreshingPlan = false;

  @override
  void initState() {
    super.initState();
    _loadUser();
    _loadPlan();
  }

  Future<void> _loadUser() async {
    final name = await ApiService.fullName();

    if (!mounted || name == null || name.isEmpty) return;

    setState(() {
      _userName = name;
    });
  }

  /// Reads the cached model output. If onboarding has not finished writing
  /// it yet, regenerate from the saved answers so the home page is never
  /// stuck with placeholder numbers.
  Future<void> _loadPlan() async {
    final planMap = await ApiService.ensurePlan();

    if (!mounted || planMap == null) return;

    setState(() {
      _plan = FitnessPlan.fromMap(planMap);
    });
  }

  /// Actual/target ratio for the small macro bars.
  static double _macroProgress(
    double actual,
    double target, {
    required double fallback,
  }) {
    if (actual <= 0 || target <= 0) return fallback;
    return (actual / target).clamp(0.0, 1.0).toDouble();
  }

  Future<void> _refreshPlan() async {
    if (_isRefreshingPlan) return;

    debugPrint('[Dashboard] refresh pressed — calling the model again');

    setState(() {
      _isRefreshingPlan = true;
    });

    final planMap = await ApiService.ensurePlan(force: true);

    debugPrint(
      '[Dashboard] refresh finished: ${planMap == null ? 'no data' : 'plan updated'}',
    );

    if (!mounted) return;

    setState(() {
      _isRefreshingPlan = false;
      if (planMap != null) _plan = FitnessPlan.fromMap(planMap);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          planMap == null
              ? 'Model is not reachable yet.'
              : 'Plan refreshed from the model.',
        ),
        backgroundColor:
            planMap == null ? const Color(0xFFB00020) : const Color(0xFF1B5E20),
      ),
    );
  }

  // ==========================================================
  // Open Workout Page
  // ==========================================================

  void _openWorkoutPage() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => WorkoutPage(
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
    );
  }

  // ==========================================================
  // Open Nutrition Page
  // ==========================================================

  void _openNutritionPage() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => NutritionPage(
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
    );
  }

  // ==========================================================
  // Re-open the body-data screens (answers are pre-filled)
  // ==========================================================

  Future<void> _openEditData() async {
    final profile = await ApiService.cachedProfile();

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UserInfoPage(
          userId:
              profile?['user_id']?.toString() ?? ApiService.guestUserId,
          fullName: _userName,
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
    );
  }

  /// Direct access to the second onboarding screen (days, meals, budget).
  Future<void> _openModelInputs() async {
    final profile = await ApiService.cachedProfile();

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ModelInputsPage(
          userId:
              profile?['user_id']?.toString() ?? ApiService.guestUserId,
          fullName: _userName,
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
    );
  }

  // ==========================================================
  // Open AI Coach Page
  // ==========================================================

  void _openAICoachPage() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AICoachPage(),
      ),
    );
  }

  // ==========================================================
  // Open Store Page
  // ==========================================================

  void _openStorePage() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => StorePage(
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
    );
  }

  // ==========================================================
  // Logout
  // ==========================================================

  Future<void> _logout() async {
    await ApiService.clearSession();

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => LoginPage(
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
    );
  }

  void _openProfileSheet(bool isDark, bool isArabic) {
    final cardColor = isDark ? const Color(0xFF191A19) : Colors.white;
    final primaryText = isDark ? Colors.white : const Color(0xFF111111);
    final secondaryText = isDark ? Colors.white60 : const Color(0xFF627064);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: secondaryText.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: neonGreen.withValues(alpha: 0.18),
                      child: const Icon(Icons.person, color: neonGreen),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _userName,
                            style: TextStyle(
                              color: primaryText,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            isArabic ? 'الملف الشخصي والإعدادات' : 'Profile & Quick Settings',
                            style: TextStyle(color: secondaryText, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ListTile(
                  leading: const Icon(Icons.monitor_weight_outlined, color: neonGreen),
                  title: Text(isArabic ? 'تعديل بيانات الجسم' : 'Edit Body Measurements', style: TextStyle(color: primaryText)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openEditData();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.tune_rounded, color: neonGreen),
                  title: Text(isArabic ? 'إعدادات الخطة والميزانية' : 'Plan Inputs & Location', style: TextStyle(color: primaryText)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openModelInputs();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.dns_outlined, color: neonGreen),
                  title: Text(isArabic ? 'عنوان سيرفر الباك إند' : 'Backend Server URL', style: TextStyle(color: primaryText)),
                  subtitle: Text(ApiService.baseUrl, style: TextStyle(color: secondaryText, fontSize: 11)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    ApiService.showServerSettingsDialog(context);
                  },
                ),
                if (widget.onThemeChanged != null)
                  ListTile(
                    leading: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, color: neonGreen),
                    title: Text(isArabic ? 'تغيير المظهر' : 'Toggle Theme', style: TextStyle(color: primaryText)),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      widget.onThemeChanged?.call();
                    },
                  ),
                if (widget.onLocaleChanged != null)
                  ListTile(
                    leading: const Icon(Icons.language_rounded, color: neonGreen),
                    title: Text(isArabic ? 'Switch to English' : 'التبديل للعربية', style: TextStyle(color: primaryText)),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      widget.onLocaleChanged?.call(Locale(isArabic ? 'en' : 'ar'));
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.logout_rounded, color: Colors.redAccent),
                  title: Text(isArabic ? 'تسجيل الخروج' : 'Sign Out', style: const TextStyle(color: Colors.redAccent)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _logout();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // ========================================================
    // Theme
    // ========================================================

    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    // ========================================================
    // Language
    // ========================================================

    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';

    // ========================================================
    // Colors
    // ========================================================

    final backgroundColor = isDark
        ? const Color(0xFF080908)
        : const Color(0xFFF5F8F5);

    final cardColor = isDark
        ? const Color(0xFF191A19)
        : Colors.white;

    final secondaryCardColor = isDark
        ? const Color(0xFF151615)
        : const Color(0xFFEFF3EF);

    final primaryTextColor = isDark
        ? Colors.white
        : const Color(0xFF111111);

    final secondaryTextColor = isDark
        ? Colors.white60
        : const Color(0xFF627064);

    final borderColor = isDark
        ? const Color(0xFF252725)
        : const Color(0xFFDCE5DD);

    return Scaffold(
      backgroundColor: backgroundColor,

      // ======================================================
      // Bottom Navigation
      // ======================================================

      bottomNavigationBar: _BottomNavigation(
        selectedIndex: _selectedIndex,
        isDark: isDark,
        secondaryTextColor: secondaryTextColor,
        isArabic: isArabic,

        onItemSelected: (index) {
          // ==================================================
          // Home
          // ==================================================

          if (index == 0) {
            setState(() {
              _selectedIndex = 0;
            });

            return;
          }

          // ==================================================
          // Train
          // ==================================================

          if (index == 1) {
            _openWorkoutPage();
            return;
          }

          // ==================================================
          // Nutrition
          // ==================================================

          if (index == 2) {
            _openNutritionPage();
            return;
          }

          // ==================================================
          // Store
          // ==================================================

          if (index == 3) {
            _openStorePage();
            return;
          }

          // ==================================================
          // Profile
          // ==================================================

          if (index == 4) {
            _openProfileSheet(isDark, isArabic);
            return;
          }
        },
      ),

      // ======================================================
      // Body
      // ======================================================

      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),

          child: Padding(
            padding: const EdgeInsets.fromLTRB(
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
                // HEADER
                // ==================================================

                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,

                        children: [
                          Text(
                            isArabic
                                ? 'صباح الخير،'
                                : 'Good morning,',

                            textDirection:
                            isArabic
                                ? TextDirection.rtl
                                : TextDirection.ltr,

                            style: TextStyle(
                              color:
                              secondaryTextColor,

                              fontSize: 14,

                              fontWeight:
                              FontWeight.w500,
                            ),
                          ),

                          const SizedBox(
                            height: 7,
                          ),

                          Text(
                            '$_userName 👋',

                            textDirection:
                            TextDirection.ltr,

                            maxLines: 1,

                            overflow:
                            TextOverflow.ellipsis,

                            style: const TextStyle(
                              fontSize: 25,

                              fontWeight:
                              FontWeight.w900,

                              letterSpacing:
                              -0.5,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ==================================================
                    // EDIT SAVED BODY DATA
                    // ==================================================

                    GestureDetector(
                      onTap: _openEditData,

                      child: Container(
                        width: 45,
                        height: 45,

                        margin: const EdgeInsets.only(right: 10),

                        decoration: BoxDecoration(
                          color: cardColor,

                          borderRadius:
                          BorderRadius.circular(14),

                          border: Border.all(
                            color: neonGreen,
                            width: 1.5,
                          ),
                        ),

                        child: const Icon(
                          Icons.edit_outlined,
                          color: neonGreen,
                          size: 21,
                        ),
                      ),
                    ),

                    // ==================================================
                    // EDIT MODEL INPUTS (DAYS / MEALS / BUDGET)
                    // ==================================================

                    GestureDetector(
                      onTap: _openModelInputs,

                      child: Container(
                        width: 45,
                        height: 45,

                        margin: const EdgeInsets.only(right: 10),

                        decoration: BoxDecoration(
                          color: cardColor,

                          borderRadius:
                          BorderRadius.circular(14),

                          border: Border.all(
                            color: neonGreen,
                            width: 1.5,
                          ),
                        ),

                        child: const Icon(
                          Icons.tune,
                          color: neonGreen,
                          size: 21,
                        ),
                      ),
                    ),

                    // ==================================================
                    // REFRESH MODEL PLAN
                    // ==================================================

                    GestureDetector(
                      onTap: _refreshPlan,

                      child: Container(
                        width: 45,
                        height: 45,

                        margin: const EdgeInsets.only(right: 10),

                        decoration: BoxDecoration(
                          color: cardColor,

                          borderRadius:
                          BorderRadius.circular(14),

                          border: Border.all(
                            color: neonGreen,
                            width: 1.5,
                          ),
                        ),

                        child: _isRefreshingPlan
                            ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: neonGreen,
                          ),
                        )
                            : const Icon(
                          Icons.refresh,
                          color: neonGreen,
                          size: 22,
                        ),
                      ),
                    ),

                    // ==================================================
                    // PROFILE / LOGOUT
                    // ==================================================

                    GestureDetector(
                      onTap: _logout,

                      child: Container(
                        width: 45,
                        height: 45,

                        decoration:
                        BoxDecoration(
                          color: cardColor,

                          borderRadius:
                          BorderRadius.circular(
                            14,
                          ),

                          border:
                          Border.all(
                            color: neonGreen,
                            width: 1.5,
                          ),
                        ),

                        child: Icon(
                          Icons.person_outline,

                          color:
                          primaryTextColor,

                          size: 25,
                        ),
                      ),
                    ),
                  ],
                ),

                // ==================================================
                // MODEL STATUS
                // ==================================================

                if (_plan != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),

                    child: Text(
                      isArabic
                          ? 'خطة AI جاهزة • ${_plan!.caloriesTarget} كالوري/يوم • ${_plan!.exercises.length} تمارين'
                          : 'AI plan ready • ${_plan!.caloriesTarget} kcal/day • '
                          '${_plan!.exercises.length} exercises',
                      textDirection: isArabic
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      style: const TextStyle(
                        color: neonGreen,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),

                const SizedBox(
                  height: 28,
                ),

                // ==================================================
                // CALORIES
                // ==================================================

                _CaloriesCard(
                  isDark: isDark,
                  cardColor: cardColor,
                  primaryTextColor:
                  primaryTextColor,
                  secondaryTextColor:
                  secondaryTextColor,
                  isArabic: isArabic,
                  targetCalories:
                  _plan?.caloriesTarget ?? 2200,
                  actualCalories:
                      _plan?.actualCalories ?? 0,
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
                      child: _MacroCard(
                        title: isArabic
                            ? 'بروتين'
                            : 'PROTEIN',

                        value:
                        '${_plan?.proteinG.round() ?? 98}g',

                        actual: _plan?.actualProteinG ?? 0,

                        progress: _macroProgress(
                          _plan?.actualProteinG ?? 0,
                          _plan?.proteinG ?? 98,
                          fallback: 0.62,
                        ),

                        color: neonGreen,

                        cardColor:
                        secondaryCardColor,

                        primaryTextColor:
                        primaryTextColor,

                        secondaryTextColor:
                        secondaryTextColor,
                      ),
                    ),

                    const SizedBox(
                      width: 10,
                    ),

                    Expanded(
                      child: _MacroCard(
                        title: isArabic
                            ? 'كربوهيدرات'
                            : 'CARBS',

                        value:
                        '${_plan?.carbsG.round() ?? 145}g',

                        actual: _plan?.actualCarbsG ?? 0,

                        progress: _macroProgress(
                          _plan?.actualCarbsG ?? 0,
                          _plan?.carbsG ?? 145,
                          fallback: 0.68,
                        ),

                        color:
                        const Color(
                          0xFFFFA21A,
                        ),

                        cardColor:
                        secondaryCardColor,

                        primaryTextColor:
                        primaryTextColor,

                        secondaryTextColor:
                        secondaryTextColor,
                      ),
                    ),

                    const SizedBox(
                      width: 10,
                    ),

                    Expanded(
                      child: _MacroCard(
                        title: isArabic
                            ? 'دهون'
                            : 'FAT',

                        value:
                        '${_plan?.fatG.round() ?? 42}g',

                        actual: _plan?.actualFatG ?? 0,

                        progress: _macroProgress(
                          _plan?.actualFatG ?? 0,
                          _plan?.fatG ?? 42,
                          fallback: 0.55,
                        ),

                        color:
                        const Color(
                          0xFFFF684D,
                        ),

                        cardColor:
                        secondaryCardColor,

                        primaryTextColor:
                        primaryTextColor,

                        secondaryTextColor:
                        secondaryTextColor,
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 16,
                ),

                // ==================================================
                // FULL MODEL OUTPUT
                // ==================================================

                if (_plan != null)
                  _ModelDetailsCard(
                    plan: _plan!,
                    isArabic: isArabic,
                    cardColor: cardColor,
                    secondaryCardColor: secondaryCardColor,
                    primaryTextColor: primaryTextColor,
                    secondaryTextColor: secondaryTextColor,
                  ),

                const SizedBox(
                  height: 16,
                ),

                // ==================================================
                // TODAY'S WORKOUT
                // ==================================================

                _WorkoutCard(
                  isArabic: isArabic,
                  workoutTitle: _plan?.workoutTitle,
                  exerciseCount: _plan?.exercises.length ?? 8,
                  minutes: _plan?.workoutMinutes ?? 45,
                  calories: _plan?.workoutCalories ?? 380,
                  onPlayPressed:
                  _openWorkoutPage,
                ),

                const SizedBox(
                  height: 16,
                ),

                // ==================================================
                // WATER
                // ==================================================

                _WaterCard(
                  isDark: isDark,

                  cardColor:
                  cardColor,

                  primaryTextColor:
                  primaryTextColor,

                  secondaryTextColor:
                  secondaryTextColor,

                  borderColor:
                  borderColor,

                  cups:
                  _waterCups,

                  totalCups:
                  _totalCups,

                  isArabic:
                  isArabic,

                  onCupPressed:
                      (index) {
                    setState(() {
                      if (_waterCups ==
                          index + 1) {
                        _waterCups--;
                      } else {
                        _waterCups =
                            index + 1;
                      }
                    });
                  },
                ),

                const SizedBox(
                  height: 16,
                ),

                // ==================================================
                // AI COACH
                // ==================================================

                _AICoachCard(
                  isDark: isDark,

                  isArabic:
                  isArabic,

                  primaryTextColor:
                  primaryTextColor,

                  secondaryTextColor:
                  secondaryTextColor,

                  borderColor:
                  borderColor,

                  onTap:
                  _openAICoachPage,
                ),

                const SizedBox(
                  height: 24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Calories Card
// ============================================================

class _CaloriesCard extends StatelessWidget {
  final bool isDark;
  final Color cardColor;
  final Color primaryTextColor;
  final Color secondaryTextColor;
  final bool isArabic;
  final int targetCalories;
  final double actualCalories;

  const _CaloriesCard({
    required this.isDark,
    required this.cardColor,
    required this.primaryTextColor,
    required this.secondaryTextColor,
    required this.isArabic,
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
            : 0.73;

    return Container(
      width: double.infinity,

      padding:
      const EdgeInsets.all(20),

      decoration:
      BoxDecoration(
        color: cardColor,

        borderRadius:
        BorderRadius.circular(24),
      ),

      child: Row(
        children: [
          SizedBox(
            width: 145,
            height: 145,

            child: Stack(
              alignment:
              Alignment.center,

              children: [
                SizedBox(
                  width: 114,
                  height: 114,

                  child:
                  CircularProgressIndicator(
                    value: progress,

                    strokeWidth: 10,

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
                      Color(
                        0xFF72FF00,
                      ),
                    ),
                  ),
                ),

                Column(
                  mainAxisSize:
                  MainAxisSize.min,

                  children: [
                    Text(
                      '$targetCalories',

                      style:
                      TextStyle(
                        color:
                        primaryTextColor,

                        fontSize: 27,

                        fontWeight:
                        FontWeight.w900,
                      ),
                    ),

                    Text(
                      '/ kcal/day',

                      textDirection:
                      TextDirection.ltr,

                      style:
                      TextStyle(
                        color:
                        secondaryTextColor,

                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(
            width: 10,
          ),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,

              children: [
                Text(
                  isArabic
                      ? 'السعرات اليومية'
                      : 'Daily Calories',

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
                  height: 6,
                ),

                Text(
                  isArabic
                      ? 'من خطة الموديل'
                      : 'From the AI model',

                  textDirection:
                  isArabic
                      ? TextDirection.rtl
                      : TextDirection.ltr,

                  style:
                  const TextStyle(
                    color:
                    Color(
                      0xFF72FF00,
                    ),

                    fontSize: 14,

                    fontWeight:
                    FontWeight.w900,
                  ),
                ),

                const SizedBox(
                  height: 15,
                ),

                _CalorieRow(
                  title: isArabic
                      ? 'الهدف'
                      : 'Target',

                  value:
                  '$targetCalories kcal',

                  color:
                  const Color(
                    0xFF72FF00,
                  ),

                  textColor:
                  secondaryTextColor,
                ),

                const SizedBox(
                  height: 10,
                ),

                _CalorieRow(
                  title: isArabic
                      ? 'إجمالي الخطة'
                      : 'Plan total',

                  value:
                  '${actualCalories.round()} kcal',

                  color:
                  const Color(
                    0xFFFF684D,
                  ),

                  textColor:
                  secondaryTextColor,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Calorie Row
// ============================================================

class _CalorieRow extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  final Color textColor;

  const _CalorieRow({
    required this.title,
    required this.value,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,

            style:
            TextStyle(
              color: textColor,
              fontSize: 12,
            ),
          ),
        ),

        Text(
          value,

          textDirection:
          TextDirection.ltr,

          style:
          TextStyle(
            color: color,

            fontSize: 12,

            fontWeight:
            FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

// ============================================================
// Macro Card
// ============================================================

class _MacroCard
    extends StatelessWidget {
  final String title;
  final String value;
  final double actual;
  final double progress;
  final Color color;
  final Color cardColor;
  final Color primaryTextColor;
  final Color secondaryTextColor;

  const _MacroCard({
    required this.title,
    required this.value,
    required this.actual,
    required this.progress,
    required this.color,
    required this.cardColor,
    required this.primaryTextColor,
    required this.secondaryTextColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 108,

      padding:
      const EdgeInsets.all(14),

      decoration:
      BoxDecoration(
        color: cardColor,

        borderRadius:
        BorderRadius.circular(16),
      ),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          Text(
            title,

            style:
            TextStyle(
              color:
              secondaryTextColor,

              fontSize: 10,

              fontWeight:
              FontWeight.w700,

              letterSpacing: 0.8,
            ),
          ),

          const SizedBox(
            height: 9,
          ),

          Text(
            value,

            textDirection:
            TextDirection.ltr,

            style:
            TextStyle(
              color:
              primaryTextColor,

              fontSize: 19,

              fontWeight:
              FontWeight.w900,
            ),
          ),

          if (actual > 0)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${actual.round()}g actual',

                textDirection: TextDirection.ltr,

                style: TextStyle(
                  color: secondaryTextColor,
                  fontSize: 9,
                ),
              ),
            ),

          const Spacer(),

          Container(
            height: 4,

            width:
            double.infinity,

            decoration:
            BoxDecoration(
              color:
              Colors.black
                  .withValues(
                alpha: 0.15,
              ),

              borderRadius:
              BorderRadius.circular(
                5,
              ),
            ),

            child:
            FractionallySizedBox(
              alignment:
              Alignment.centerLeft,

              widthFactor:
              progress,

              child: Container(
                decoration:
                BoxDecoration(
                  color: color,

                  borderRadius:
                  BorderRadius.circular(
                    5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Full model output card
// ============================================================

class _ModelDetailsCard extends StatelessWidget {
  final FitnessPlan plan;
  final bool isArabic;
  final Color cardColor;
  final Color secondaryCardColor;
  final Color primaryTextColor;
  final Color secondaryTextColor;

  const _ModelDetailsCard({
    required this.plan,
    required this.isArabic,
    required this.cardColor,
    required this.secondaryCardColor,
    required this.primaryTextColor,
    required this.secondaryTextColor,
  });

  Widget _metric(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: secondaryCardColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
          color: primaryTextColor,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final metrics = <Widget>[
      if (plan.bmi > 0) _metric('BMI', plan.bmi.toStringAsFixed(1)),
      if (plan.bmrKcal > 0) _metric('BMR', '${plan.bmrKcal.round()} kcal'),
      if (plan.tdeeKcal > 0) _metric('TDEE', '${plan.tdeeKcal.round()} kcal'),
      if (plan.actualCalories > 0)
        _metric(
          isArabic ? 'كالوري فعلي' : 'Actual kcal',
          plan.actualCalories.round().toString(),
        ),
      if (plan.actualProteinG > 0)
        _metric(
          isArabic ? 'بروتين فعلي' : 'Actual protein',
          '${plan.actualProteinG.round()}g',
        ),
      if (plan.actualCarbsG > 0)
        _metric(
          isArabic ? 'كربوهيدرات فعلية' : 'Actual carbs',
          '${plan.actualCarbsG.round()}g',
        ),
      if (plan.actualFatG > 0)
        _metric(
          isArabic ? 'دهون فعلية' : 'Actual fat',
          '${plan.actualFatG.round()}g',
        ),
      if (plan.splitType.isNotEmpty)
        _metric(
          isArabic ? 'النظام' : 'Split',
          plan.splitType,
        ),
      _metric(
        isArabic ? 'أيام التدريب' : 'Training days',
        '${plan.trainingDays}',
      ),
      if (plan.progressionAction.isNotEmpty)
        _metric(
          isArabic ? 'توصية الموديل' : 'Model action',
          plan.progressionAction,
        ),
      if (plan.progressionConfidence > 0)
        _metric(
          isArabic ? 'ثقة الموديل' : 'Confidence',
          '${(plan.progressionConfidence * 100).round()}%',
        ),
      if (plan.meals.isNotEmpty)
        _metric(
          isArabic ? 'وجبات' : 'Meals',
          '${plan.meals.length}',
        ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF72FF00).withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isArabic ? 'مخرجات الموديل' : 'AI MODEL OUTPUT',
            style: const TextStyle(
              color: Color(0xFF72FF00),
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: metrics,
          ),
          if (plan.modelType.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              '${isArabic ? 'الموديل' : 'Model'}: ${plan.modelType}',
              style: TextStyle(
                color: secondaryTextColor,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (plan.warnings.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '${isArabic ? 'تنبيهات' : 'Warnings'}: '
              '${plan.warnings.take(2).join(' • ')}',
              style: TextStyle(
                color: secondaryTextColor,
                fontSize: 10,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================
// Workout Card
// ============================================================

class _WorkoutCard
    extends StatelessWidget {
  final bool isArabic;
  final String? workoutTitle;
  final int exerciseCount;
  final int minutes;
  final int calories;

  final VoidCallback onPlayPressed;

  const _WorkoutCard({
    required this.isArabic,
    required this.onPlayPressed,
    this.workoutTitle,
    required this.exerciseCount,
    required this.minutes,
    required this.calories,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPlayPressed,

      child: Container(
        height: 140,

        width: double.infinity,

        decoration:
        BoxDecoration(
          borderRadius:
          BorderRadius.circular(22),

          gradient:
          const LinearGradient(
            colors: [
              Color(0xFF080909),
              Color(0xFF151716),
            ],

            begin:
            Alignment.centerLeft,

            end:
            Alignment.centerRight,
          ),
        ),

        child: Stack(
          children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius:
                BorderRadius.circular(
                  22,
                ),

                child: Opacity(
                  opacity: 0.35,

                  child: Image.asset(
                    'assets/images/cbum.png',

                    fit: BoxFit.cover,

                    alignment:
                    Alignment.center,
                  ),
                ),
              ),
            ),

            Positioned.fill(
              child: Container(
                decoration:
                BoxDecoration(
                  borderRadius:
                  BorderRadius.circular(
                    22,
                  ),

                  gradient:
                  const LinearGradient(
                    colors: [
                      Colors.black,
                      Colors.transparent,
                    ],

                    begin:
                    Alignment.centerLeft,

                    end:
                    Alignment.centerRight,
                  ),
                ),
              ),
            ),

            Padding(
              padding:
              const EdgeInsets.all(
                20,
              ),

              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,

                children: [
                  Text(
                    isArabic
                        ? 'تمرين اليوم'
                        : "TODAY'S WORKOUT",

                    textDirection:
                    isArabic
                        ? TextDirection.rtl
                        : TextDirection.ltr,

                    style:
                    const TextStyle(
                      color:
                      Color(
                        0xFF72FF00,
                      ),

                      fontSize: 10,

                      fontWeight:
                      FontWeight.w900,

                      letterSpacing: 1,
                    ),
                  ),

                  const SizedBox(
                    height: 10,
                  ),

                  Text(
                    workoutTitle ??
                        (isArabic
                            ? 'تمرين الجزء العلوي'
                            : 'Upper Body Push'),

                    textDirection:
                    isArabic
                        ? TextDirection.rtl
                        : TextDirection.ltr,

                    style:
                    const TextStyle(
                      color:
                      Colors.white,

                      fontSize: 17,

                      fontWeight:
                      FontWeight.w900,
                    ),
                  ),

                  const SizedBox(
                    height: 9,
                  ),

                  Text(
                    isArabic
                        ? '$exerciseCount تمارين • $minutes دقيقة • $calories كالوري'
                        : '$exerciseCount exercises • $minutes min • $calories kcal',

                    textDirection:
                    isArabic
                        ? TextDirection.rtl
                        : TextDirection.ltr,

                    style:
                    const TextStyle(
                      color:
                      Colors.white70,

                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),

            Positioned(
              right: 20,
              top: 48,

              child: GestureDetector(
                onTap:
                onPlayPressed,

                child: Container(
                  width: 45,
                  height: 45,

                  decoration:
                  BoxDecoration(
                    color:
                    const Color(
                      0xFF72FF00,
                    ),

                    borderRadius:
                    BorderRadius.circular(
                      14,
                    ),
                  ),

                  child:
                  const Icon(
                    Icons.play_arrow,

                    color:
                    Colors.black,

                    size: 24,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Water Card
// ============================================================

class _WaterCard
    extends StatelessWidget {
  final bool isDark;
  final Color cardColor;
  final Color primaryTextColor;
  final Color secondaryTextColor;
  final Color borderColor;

  final int cups;
  final int totalCups;

  final bool isArabic;

  final ValueChanged<int>
  onCupPressed;

  const _WaterCard({
    required this.isDark,
    required this.cardColor,
    required this.primaryTextColor,
    required this.secondaryTextColor,
    required this.borderColor,
    required this.cups,
    required this.totalCups,
    required this.isArabic,
    required this.onCupPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width:
      double.infinity,

      padding:
      const EdgeInsets.all(20),

      decoration:
      BoxDecoration(
        color:
        cardColor,

        borderRadius:
        BorderRadius.circular(22),
      ),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,

                  children: [
                    Text(
                      isArabic
                          ? 'كمية المياه'
                          : 'Water Intake',

                      textDirection:
                      isArabic
                          ? TextDirection.rtl
                          : TextDirection.ltr,

                      style:
                      TextStyle(
                        color:
                        secondaryTextColor,

                        fontSize: 13,
                      ),
                    ),

                    const SizedBox(
                      height: 4,
                    ),

                    RichText(
                      textDirection:
                      TextDirection.ltr,

                      text:
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '1.8L',

                            style:
                            TextStyle(
                              color:
                              primaryTextColor,

                              fontSize:
                              21,

                              fontWeight:
                              FontWeight.w900,
                            ),
                          ),

                          TextSpan(
                            text:
                            ' / 3L',

                            style:
                            TextStyle(
                              color:
                              secondaryTextColor,

                              fontSize:
                              13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const Icon(
                Icons.water_drop,

                color:
                Color(
                  0xFF5EC7FF,
                ),

                size: 38,
              ),
            ],
          ),

          const SizedBox(
            height: 15,
          ),

          Container(
            height: 8,

            width:
            double.infinity,

            decoration:
            BoxDecoration(
              color: isDark
                  ? const Color(
                0xFF343534,
              )
                  : const Color(
                0xFFDCE5DE,
              ),

              borderRadius:
              BorderRadius.circular(
                10,
              ),
            ),

            child:
            FractionallySizedBox(
              alignment:
              Alignment.centerLeft,

              widthFactor:
              cups / totalCups,

              child: Container(
                decoration:
                BoxDecoration(
                  color:
                  const Color(
                    0xFF36AFFF,
                  ),

                  borderRadius:
                  BorderRadius.circular(
                    10,
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(
            height: 12,
          ),

          Row(
            mainAxisAlignment:
            MainAxisAlignment
                .spaceBetween,

            children:
            List.generate(
              totalCups,
                  (index) {
                final filled =
                    index < cups;

                return GestureDetector(
                  onTap: () {
                    onCupPressed(
                      index,
                    );
                  },

                  child: Container(
                    width: 35,
                    height: 35,

                    decoration:
                    BoxDecoration(
                      color: filled
                          ? const Color(
                        0xFF173B4C,
                      )
                          : Colors.transparent,

                      borderRadius:
                      BorderRadius.circular(
                        9,
                      ),

                      border:
                      Border.all(
                        color: filled
                            ? const Color(
                          0xFF3185AC,
                        )
                            : borderColor,
                      ),
                    ),

                    child: Icon(
                      filled
                          ? Icons.water_drop
                          : Icons.circle_outlined,

                      color: filled
                          ? const Color(
                        0xFF5EC7FF,
                      )
                          : secondaryTextColor,

                      size: filled
                          ? 16
                          : 10,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// AI Coach Card
// ============================================================

class _AICoachCard
    extends StatelessWidget {
  final bool isDark;
  final bool isArabic;

  final Color primaryTextColor;
  final Color secondaryTextColor;
  final Color borderColor;

  // ==========================================================
  // Open AI Coach
  // ==========================================================

  final VoidCallback onTap;

  const _AICoachCard({
    required this.isDark,
    required this.isArabic,
    required this.primaryTextColor,
    required this.secondaryTextColor,
    required this.borderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      // ======================================================
      // Open AI Chatbot
      // ======================================================

      onTap: onTap,

      child: Container(
        width:
        double.infinity,

        padding:
        const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),

        decoration:
        BoxDecoration(
          color: isDark
              ? const Color(
            0xFF101B0D,
          )
              : const Color(
            0xFFF3FAEE,
          ),

          borderRadius:
          BorderRadius.circular(22),

          border:
          Border.all(
            color: isDark
                ? const Color(
              0xFF315C20,
            )
                : const Color(
              0xFFB8DDA5,
            ),

            width: 1,
          ),
        ),

        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,

              decoration:
              BoxDecoration(
                color:
                const Color(
                  0xFF72FF00,
                ),

                borderRadius:
                BorderRadius.circular(
                  15,
                ),
              ),

              child:
              const Center(
                child: Text(
                  '🤖',

                  style:
                  TextStyle(
                    fontSize: 24,
                  ),
                ),
              ),
            ),

            const SizedBox(
              width: 15,
            ),

            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,

                children: [
                  const Text(
                    'AI Coach',

                    textDirection:
                    TextDirection.ltr,

                    style:
                    TextStyle(
                      color:
                      Color(
                        0xFF72FF00,
                      ),

                      fontSize: 12,

                      fontWeight:
                      FontWeight.w900,
                    ),
                  ),

                  const SizedBox(
                    height: 5,
                  ),

                  Text(
                    isArabic
                        ? 'اسألني أي شيء عن أهدافك الرياضية'
                        : 'Ask me anything about your fitness goals',

                    textDirection:
                    isArabic
                        ? TextDirection.rtl
                        : TextDirection.ltr,

                    maxLines: 2,

                    overflow:
                    TextOverflow.ellipsis,

                    style:
                    TextStyle(
                      color:
                      primaryTextColor,

                      fontSize: 14,

                      fontWeight:
                      FontWeight.w800,

                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(
              width: 8,
            ),

            Icon(
              isArabic
                  ? Icons.chevron_left
                  : Icons.chevron_right,

              color:
              const Color(
                0xFF72FF00,
              ),

              size: 27,
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Bottom Navigation
// ============================================================

class _BottomNavigation
    extends StatelessWidget {
  final int selectedIndex;

  final bool isDark;
  final bool isArabic;

  final Color secondaryTextColor;

  final ValueChanged<int>
  onItemSelected;

  const _BottomNavigation({
    required this.selectedIndex,
    required this.isDark,
    required this.isArabic,
    required this.secondaryTextColor,
    required this.onItemSelected,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      (
      Icons.home_outlined,
      Icons.home,
      'Home',
      'الرئيسية',
      ),
      (
      Icons.fitness_center_outlined,
      Icons.fitness_center,
      'Train',
      'التمرين',
      ),
      (
      Icons.restaurant_outlined,
      Icons.restaurant,
      'Nutrition',
      'التغذية',
      ),
      (
      Icons.shopping_bag_outlined,
      Icons.shopping_bag,
      'Store',
      'المتجر',
      ),
      (
      Icons.person_outline,
      Icons.person,
      'Profile',
      'الحساب',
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
            mainAxisAlignment:
            MainAxisAlignment
                .spaceAround,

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
                    onTap: () {
                      onItemSelected(
                        index,
                      );
                    },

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
                            milliseconds: 200,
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