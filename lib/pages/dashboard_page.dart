import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/fitness_plan.dart';
import 'workout_page.dart';
import 'ai_coach_page.dart';
import 'profile_page.dart';
import 'user_info.dart';
import 'model_inputs_page.dart';
import '../theme/app_theme.dart';
import '../widgets/forma_bottom_nav.dart';

/// ============================================================
/// FORMA AI - Dashboard Page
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
/// - AI Coach tab + FAB
/// ============================================================

class DashboardPage extends StatefulWidget {
  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;

  const DashboardPage({super.key, this.onLocaleChanged, this.onThemeChanged});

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

  static const Color neonGreen = FormaColors.primary;

  // ==========================================================
  // Bottom Navigation
  // ==========================================================

  // ==========================================================
  // Water
  // ==========================================================

  int _waterCups = 0;
  String _trainingLocation = 'gym';
  bool _changingLocation = false;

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
    _loadDashboardState();
  }

  Future<void> _loadDashboardState() async {
    final cups = await ApiService.waterCupsToday();
    final location = await ApiService.cachedTrainingLocation();
    if (!mounted) return;
    setState(() {
      _waterCups = cups;
      _trainingLocation = location;
    });
  }

  Future<void> _changeLocation(String location) async {
    if (_changingLocation || location == _trainingLocation) return;
    setState(() {
      _changingLocation = true;
      _trainingLocation = location;
    });
    await ApiService.saveTrainingLocation(location);
    final planMap = await ApiService.ensurePlan(force: true);
    if (!mounted) return;
    setState(() {
      _changingLocation = false;
      if (planMap != null) _plan = FitnessPlan.fromMap(planMap);
    });
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          location == 'home'
              ? (isArabic
                    ? 'Home: كاميرا AI متاحة في Train'
                    : 'Home: AI camera is available in Train')
              : (isArabic
                    ? 'Gym: جدول أسبوعي وفيديوهات'
                    : 'Gym: weekly schedule and videos'),
        ),
      ),
    );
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
    if (actual <= 0 || target <= 0) return 0;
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
        backgroundColor: planMap == null
            ? const Color(0xFFD64533)
            : const Color(0xFF0B7C74),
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
          userId: profile?['user_id']?.toString(),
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
          userId: profile?['user_id']?.toString(),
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
      MaterialPageRoute(builder: (_) => const AICoachPage()),
    );
  }

  void _openProfilePage() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfilePage(
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
    ).then((_) {
      _loadUser();
      _loadDashboardState();
    });
  }

  @override
  Widget build(BuildContext context) {
    // ========================================================
    // Theme
    // ========================================================

    final isDark = Theme.of(context).brightness == Brightness.dark;

    // ========================================================
    // Language
    // ========================================================

    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    // ========================================================
    // Colors
    // ========================================================

    final backgroundColor = isDark
        ? const Color(0xFF070D18)
        : const Color(0xFFF4F7FA);

    final cardColor = isDark ? const Color(0xFF0E1728) : Colors.white;

    final secondaryCardColor = isDark
        ? const Color(0xFF0E1728)
        : const Color(0xFFEAEEF4);

    final primaryTextColor = isDark ? Colors.white : const Color(0xFF0C1A2E);

    final secondaryTextColor = isDark
        ? Colors.white60
        : const Color(0xFF5B6B82);

    final borderColor = isDark
        ? const Color(0xFF142036)
        : const Color(0xFFDCE4EE);

    return Scaffold(
      backgroundColor: backgroundColor,

      // ======================================================
      // Bottom Navigation
      // ======================================================
      bottomNavigationBar: FormaBottomNavBar(
        currentIndex: FormaBottomNavBar.homeIndex,
        onLocaleChanged: widget.onLocaleChanged,
        onThemeChanged: widget.onThemeChanged,
      ),
      floatingActionButton: AiCoachFab(
        onLocaleChanged: widget.onLocaleChanged,
        onThemeChanged: widget.onThemeChanged,
      ),

      // ======================================================
      // Body
      // ======================================================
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
                  // HEADER
                  // ==================================================

                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,

                          children: [
                            Text(
                              isArabic
                                  ? (DateTime.now().hour < 12
                                        ? 'صباح الخير،'
                                        : 'مساء الخير،')
                                  : (DateTime.now().hour < 12
                                        ? 'Good morning,'
                                        : 'Good evening,'),

                              textDirection: isArabic
                                  ? TextDirection.rtl
                                  : TextDirection.ltr,

                              style: TextStyle(
                                color: secondaryTextColor,

                                fontSize: 14,

                                fontWeight: FontWeight.w500,
                              ),
                            ),

                            const SizedBox(height: 7),

                            Text(
                              _userName,

                              textDirection: TextDirection.ltr,

                              maxLines: 1,

                              overflow: TextOverflow.ellipsis,

                              style: const TextStyle(
                                fontSize: 27,

                                fontWeight: FontWeight.w800,

                                letterSpacing: -0.5,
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

                            borderRadius: BorderRadius.circular(14),

                            border: Border.all(color: borderColor),
                          ),

                          child: Icon(
                            Icons.edit_outlined,
                            color: primaryTextColor,
                            size: 20,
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

                            borderRadius: BorderRadius.circular(14),

                            border: Border.all(color: borderColor),
                          ),

                          child: Icon(
                            Icons.tune,
                            color: primaryTextColor,
                            size: 20,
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

                            borderRadius: BorderRadius.circular(14),

                            border: Border.all(color: borderColor),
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
                        onTap: _openProfilePage,

                        child: Container(
                          width: 45,
                          height: 45,

                          decoration: BoxDecoration(
                            color: cardColor,

                            borderRadius: BorderRadius.circular(14),

                            border: Border.all(color: borderColor),
                          ),

                          child: Icon(
                            Icons.person_outline,

                            color: primaryTextColor,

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
                        style: TextStyle(
                          color: isDark
                              ? FormaColors.accent
                              : FormaColors.accentDark,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),

                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _ModeCard(
                          selected: _trainingLocation == 'home',
                          icon: Icons.videocam_rounded,
                          title: isArabic ? 'المنزل' : 'Home',
                          subtitle: isArabic
                              ? 'كاميرا AI • تتبع الحركة'
                              : 'AI camera • form tracking',
                          onTap: _changingLocation
                              ? null
                              : () => _changeLocation('home'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _ModeCard(
                          selected: _trainingLocation == 'gym',
                          icon: Icons.calendar_month_rounded,
                          title: isArabic ? 'الجيم' : 'Gym',
                          subtitle: isArabic
                              ? 'جدول أسبوعي • بدون كاميرا'
                              : 'Weekly schedule • no camera',
                          onTap: _changingLocation
                              ? null
                              : () => _changeLocation('gym'),
                        ),
                      ),
                    ],
                  ),
                  if (_plan == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(
                        isArabic
                            ? 'لسه مفيش خطة من السيرفر — الأرقام هتظهر بعد توليدها، مش أرقام تجريبية.'
                            : 'No server plan yet — numbers appear after it is generated, never as demo values.',
                        style: TextStyle(
                          color: secondaryTextColor,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ),
                  const SizedBox(height: 28),
                  FormaSectionTitle(
                    eyebrow: isArabic ? 'اليوم' : 'Today',
                    title: isArabic ? 'التغذية' : 'Nutrition',
                  ),
                  const SizedBox(height: 14),

                  // ==================================================
                  // CALORIES
                  // ==================================================
                  _CaloriesCard(
                    isDark: isDark,
                    cardColor: cardColor,
                    primaryTextColor: primaryTextColor,
                    secondaryTextColor: secondaryTextColor,
                    isArabic: isArabic,
                    targetCalories: _plan?.caloriesTarget ?? 0,
                    actualCalories: _plan?.actualCalories ?? 0,
                  ),

                  const SizedBox(height: 16),

                  // ==================================================
                  // MACROS
                  // ==================================================
                  Row(
                    children: [
                      Expanded(
                        child: _MacroCard(
                          title: isArabic ? 'بروتين' : 'PROTEIN',

                          value: _plan == null || _plan!.proteinG <= 0
                              ? '--'
                              : '${_plan!.proteinG.round()}g',

                          actual: _plan?.actualProteinG ?? 0,

                          progress: _macroProgress(
                            _plan?.actualProteinG ?? 0,
                            _plan?.proteinG ?? 0,
                            fallback: 0,
                          ),

                          color: neonGreen,

                          cardColor: secondaryCardColor,

                          primaryTextColor: primaryTextColor,

                          secondaryTextColor: secondaryTextColor,
                        ),
                      ),

                      const SizedBox(width: 10),

                      Expanded(
                        child: _MacroCard(
                          title: isArabic ? 'كربوهيدرات' : 'CARBS',

                          value: _plan == null || _plan!.carbsG <= 0
                              ? '--'
                              : '${_plan!.carbsG.round()}g',

                          actual: _plan?.actualCarbsG ?? 0,

                          progress: _macroProgress(
                            _plan?.actualCarbsG ?? 0,
                            _plan?.carbsG ?? 0,
                            fallback: 0,
                          ),

                          color: const Color(0xFFF2B04A),

                          cardColor: secondaryCardColor,

                          primaryTextColor: primaryTextColor,

                          secondaryTextColor: secondaryTextColor,
                        ),
                      ),

                      const SizedBox(width: 10),

                      Expanded(
                        child: _MacroCard(
                          title: isArabic ? 'دهون' : 'FAT',

                          value: _plan == null || _plan!.fatG <= 0
                              ? '--'
                              : '${_plan!.fatG.round()}g',

                          actual: _plan?.actualFatG ?? 0,

                          progress: _macroProgress(
                            _plan?.actualFatG ?? 0,
                            _plan?.fatG ?? 0,
                            fallback: 0,
                          ),

                          color: const Color(0xFFFF7A66),

                          cardColor: secondaryCardColor,

                          primaryTextColor: primaryTextColor,

                          secondaryTextColor: secondaryTextColor,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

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

                  const SizedBox(height: 16),

                  // ==================================================
                  // TODAY'S WORKOUT
                  // ==================================================
                  FormaSectionTitle(
                    eyebrow: isArabic ? 'التدريب' : 'Training',
                    title: isArabic ? 'تمرينك' : 'Your workout',
                  ),
                  const SizedBox(height: 14),
                  _WorkoutCard(
                    isArabic: isArabic,
                    workoutTitle: _plan == null || _plan!.workoutTitle.isEmpty
                        ? null
                        : _plan!.workoutTitle,
                    isRestDay: _plan?.isRestDay ?? false,
                    exerciseCount: _plan?.exercises.length ?? 0,
                    minutes: _plan?.workoutMinutes ?? 0,
                    calories: _plan?.workoutCalories ?? 0,
                    onPlayPressed: _openWorkoutPage,
                  ),

                  const SizedBox(height: 16),

                  // ==================================================
                  // WATER
                  // ==================================================
                  _WaterCard(
                    isDark: isDark,

                    cardColor: cardColor,

                    primaryTextColor: primaryTextColor,

                    secondaryTextColor: secondaryTextColor,

                    borderColor: borderColor,

                    cups: _waterCups,

                    totalCups: _totalCups,

                    isArabic: isArabic,

                    onCupPressed: (index) {
                      setState(() {
                        if (_waterCups == index + 1) {
                          _waterCups--;
                        } else {
                          _waterCups = index + 1;
                        }
                      });
                      ApiService.saveWaterCupsToday(_waterCups);
                    },
                  ),

                  const SizedBox(height: 16),

                  // ==================================================
                  // AI COACH
                  // ==================================================
                  _AICoachCard(
                    isDark: isDark,

                    isArabic: isArabic,

                    primaryTextColor: primaryTextColor,

                    secondaryTextColor: secondaryTextColor,

                    borderColor: borderColor,

                    onTap: _openAICoachPage,
                  ),

                  const SizedBox(height: 24),
                ],
              ),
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
    final progress = targetCalories > 0 && actualCalories > 0
        ? (actualCalories / targetCalories).clamp(0.0, 1.0).toDouble()
        : 0.0;

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: cardColor,

        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),

      child: Row(
        children: [
          SizedBox(
            width: 145,
            height: 145,

            child: Stack(
              alignment: Alignment.center,

              children: [
                SizedBox(
                  width: 114,
                  height: 114,

                  child: CircularProgressIndicator(
                    value: progress,

                    strokeWidth: 10,

                    backgroundColor: isDark
                        ? const Color(0xFF22314F)
                        : const Color(0xFFDCE4EE),

                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFFB7E04A),
                    ),
                  ),
                ),

                Column(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    Text(
                      targetCalories > 0 ? '$targetCalories' : '--',

                      style: TextStyle(
                        color: primaryTextColor,

                        fontSize: 27,

                        fontWeight: FontWeight.w900,
                      ),
                    ),

                    Text(
                      '/ kcal/day',

                      textDirection: TextDirection.ltr,

                      style: TextStyle(color: secondaryTextColor, fontSize: 10),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  isArabic ? 'السعرات اليومية' : 'Daily Calories',

                  textDirection: isArabic
                      ? TextDirection.rtl
                      : TextDirection.ltr,

                  style: TextStyle(color: secondaryTextColor, fontSize: 12),
                ),

                const SizedBox(height: 6),

                Text(
                  isArabic ? 'من خطة الموديل' : 'From the AI model',

                  textDirection: isArabic
                      ? TextDirection.rtl
                      : TextDirection.ltr,

                  style: const TextStyle(
                    color: Color(0xFFB7E04A),

                    fontSize: 14,

                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 15),

                _CalorieRow(
                  title: isArabic ? 'الهدف' : 'Target',

                  value: targetCalories > 0 ? '$targetCalories kcal' : '--',

                  color: const Color(0xFFB7E04A),

                  textColor: secondaryTextColor,
                ),

                const SizedBox(height: 10),

                _CalorieRow(
                  title: isArabic ? 'إجمالي الخطة' : 'Plan total',

                  value: actualCalories > 0
                      ? '${actualCalories.round()} kcal'
                      : '--',

                  color: const Color(0xFFFF7A66),

                  textColor: secondaryTextColor,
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
          child: Text(title, style: TextStyle(color: textColor, fontSize: 12)),
        ),

        Text(
          value,

          textDirection: TextDirection.ltr,

          style: TextStyle(
            color: color,

            fontSize: 12,

            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

// ============================================================
// Macro Card
// ============================================================

class _MacroCard extends StatelessWidget {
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
      height: 112,

      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: cardColor,

        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            title,

            style: TextStyle(
              color: secondaryTextColor,

              fontSize: 10,

              fontWeight: FontWeight.w700,

              letterSpacing: 0.8,
            ),
          ),

          const SizedBox(height: 9),

          Text(
            value,

            textDirection: TextDirection.ltr,

            style: TextStyle(
              color: primaryTextColor,

              fontSize: 19,

              fontWeight: FontWeight.w900,
            ),
          ),

          if (actual > 0)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${actual.round()}g actual',

                textDirection: TextDirection.ltr,

                style: TextStyle(color: secondaryTextColor, fontSize: 9),
              ),
            ),

          const Spacer(),

          Container(
            height: 4,

            width: double.infinity,

            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.15),

              borderRadius: BorderRadius.circular(5),
            ),

            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,

              widthFactor: progress,

              child: Container(
                decoration: BoxDecoration(
                  color: color,

                  borderRadius: BorderRadius.circular(5),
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
        _metric(isArabic ? 'النظام' : 'Split', plan.splitType),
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
        _metric(isArabic ? 'وجبات' : 'Meals', '${plan.meals.length}'),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isArabic ? 'مخرجات الموديل' : 'AI MODEL OUTPUT',
            style: TextStyle(
              color: Theme.of(context).brightness == Brightness.dark
                  ? FormaColors.accent
                  : FormaColors.accentDark,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: metrics),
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

class _WorkoutCard extends StatelessWidget {
  final bool isArabic;
  final String? workoutTitle;
  final int exerciseCount;
  final int minutes;
  final int calories;
  final bool isRestDay;

  final VoidCallback onPlayPressed;

  const _WorkoutCard({
    required this.isArabic,
    required this.onPlayPressed,
    this.workoutTitle,
    required this.exerciseCount,
    required this.minutes,
    required this.calories,
    this.isRestDay = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPlayPressed,

      child: Container(
        height: 152,

        width: double.infinity,

        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),

          gradient: FormaColors.heroGradient,
        ),

        child: Stack(
          children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),

                child: Opacity(
                  opacity: 0.28,

                  child: Image.asset(
                    'assets/images/cbum.png',

                    fit: BoxFit.cover,

                    alignment: Alignment.center,
                  ),
                ),
              ),
            ),

            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),

                  gradient: const LinearGradient(
                    colors: [Colors.black, Colors.transparent],

                    begin: Alignment.centerLeft,

                    end: Alignment.centerRight,
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(20),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    isRestDay
                        ? (isArabic
                              ? 'يوم راحة • التمرين الجاي'
                              : 'REST DAY • NEXT SESSION')
                        : (isArabic ? 'تمرين اليوم' : "TODAY'S WORKOUT"),

                    textDirection: isArabic
                        ? TextDirection.rtl
                        : TextDirection.ltr,

                    style: const TextStyle(
                      color: Color(0xFFB7E04A),

                      fontSize: 10,

                      fontWeight: FontWeight.w900,

                      letterSpacing: 1,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    workoutTitle ?? (isArabic ? 'لسه مفيش خطة' : 'No plan yet'),

                    textDirection: isArabic
                        ? TextDirection.rtl
                        : TextDirection.ltr,

                    style: const TextStyle(
                      color: Colors.white,

                      fontSize: 20,

                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),

                  const SizedBox(height: 9),

                  Text(
                    exerciseCount == 0
                        ? (isArabic
                              ? 'افتح Train بعد توليد الخطة'
                              : 'Open Train after your plan is generated')
                        : isArabic
                        ? '$exerciseCount تمارين${minutes > 0 ? ' • $minutes دقيقة' : ''}${calories > 0 ? ' • $calories كالوري' : ''}'
                        : '$exerciseCount exercises${minutes > 0 ? ' • $minutes min' : ''}${calories > 0 ? ' • $calories kcal' : ''}',

                    textDirection: isArabic
                        ? TextDirection.rtl
                        : TextDirection.ltr,

                    style: const TextStyle(color: Colors.white70, fontSize: 10),
                  ),
                ],
              ),
            ),

            Positioned(
              right: 20,
              top: 48,

              child: GestureDetector(
                onTap: onPlayPressed,

                child: Container(
                  width: 45,
                  height: 45,

                  decoration: BoxDecoration(
                    color: FormaColors.primary,

                    shape: BoxShape.circle,
                  ),

                  child: const Icon(
                    Icons.play_arrow,

                    color: FormaColors.onPrimary,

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

class _WaterCard extends StatelessWidget {
  final bool isDark;
  final Color cardColor;
  final Color primaryTextColor;
  final Color secondaryTextColor;
  final Color borderColor;

  final int cups;
  final int totalCups;

  final bool isArabic;

  final ValueChanged<int> onCupPressed;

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
      width: double.infinity,

      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: cardColor,

        borderRadius: BorderRadius.circular(24),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      isArabic ? 'كمية المياه' : 'Water Intake',

                      textDirection: isArabic
                          ? TextDirection.rtl
                          : TextDirection.ltr,

                      style: TextStyle(color: secondaryTextColor, fontSize: 13),
                    ),

                    const SizedBox(height: 4),

                    RichText(
                      textDirection: TextDirection.ltr,

                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: '$cups',

                            style: TextStyle(
                              color: primaryTextColor,

                              fontSize: 21,

                              fontWeight: FontWeight.w900,
                            ),
                          ),

                          TextSpan(
                            text:
                                ' / $totalCups ${isArabic ? 'أكواب' : 'cups'}',

                            style: TextStyle(
                              color: secondaryTextColor,

                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const Icon(Icons.water_drop, color: Color(0xFF4FA8E0), size: 38),
            ],
          ),

          const SizedBox(height: 15),

          Container(
            height: 8,

            width: double.infinity,

            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1A2947) : const Color(0xFFDCE4EE),

              borderRadius: BorderRadius.circular(10),
            ),

            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,

              widthFactor: cups / totalCups,

              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF4FA8E0),

                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,

            children: List.generate(totalCups, (index) {
              final filled = index < cups;

              return GestureDetector(
                onTap: () {
                  onCupPressed(index);
                },

                child: Container(
                  width: 35,
                  height: 35,

                  decoration: BoxDecoration(
                    color: filled
                        ? const Color(0xFF0C2A3A)
                        : Colors.transparent,

                    borderRadius: BorderRadius.circular(9),

                    border: Border.all(
                      color: filled ? const Color(0xFF2E7FA8) : borderColor,
                    ),
                  ),

                  child: Icon(
                    filled ? Icons.water_drop : Icons.circle_outlined,

                    color: filled
                        ? const Color(0xFF4FA8E0)
                        : secondaryTextColor,

                    size: filled ? 16 : 10,
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// AI Coach Card
// ============================================================

class _AICoachCard extends StatelessWidget {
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
        width: double.infinity,

        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),

        decoration: BoxDecoration(
          color: isDark ? FormaColors.darkSurface : Colors.white,

          borderRadius: BorderRadius.circular(24),

          border: Border.all(
            color: isDark ? FormaColors.darkBorder : FormaColors.lightBorder,
          ),
        ),

        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,

              decoration: BoxDecoration(
                gradient: FormaColors.primaryGradient,

                borderRadius: BorderRadius.circular(15),
              ),

              child: const Icon(
                Icons.smart_toy_rounded,
                color: FormaColors.onPrimary,
                size: 26,
              ),
            ),

            const SizedBox(width: 15),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    'AI Coach',

                    textDirection: TextDirection.ltr,

                    style: TextStyle(
                      color: isDark
                          ? FormaColors.accent
                          : FormaColors.accentDark,

                      fontSize: 11,

                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),

                  const SizedBox(height: 5),

                  Text(
                    isArabic
                        ? 'اسألني أي شيء عن أهدافك الرياضية'
                        : 'Ask me anything about your fitness goals',

                    textDirection: isArabic
                        ? TextDirection.rtl
                        : TextDirection.ltr,

                    maxLines: 2,

                    overflow: TextOverflow.ellipsis,

                    style: TextStyle(
                      color: primaryTextColor,

                      fontSize: 14,

                      fontWeight: FontWeight.w800,

                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 8),

            Icon(
              isArabic ? Icons.chevron_left : Icons.chevron_right,

              color: const Color(0xFFB7E04A),

              size: 27,
            ),
          ],
        ),
      ),
    );
  }
}

/// Home (vision) vs Gym (schedule) mode selector card. The selected mode
/// is unmistakable: lime edge + filled check; the other stays quiet.
class _ModeCard extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _ModeCard({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(FormaRadii.card),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected
                ? (isDark
                      ? FormaColors.darkSurfaceRaised
                      : const Color(0xFFEFF6E3))
                : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(FormaRadii.card),
            border: Border.all(
              color: selected ? FormaColors.primary : theme.colorScheme.outline,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  FormaIconBadge(
                    icon: icon,
                    color: selected
                        ? (isDark
                              ? FormaColors.primary
                              : FormaColors.primaryDark)
                        : null,
                    size: 40,
                  ),
                  const Spacer(),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    color: selected
                        ? (isDark
                              ? FormaColors.primary
                              : FormaColors.primaryDark)
                        : theme.colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(title, style: theme.textTheme.titleLarge),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 11.5,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
