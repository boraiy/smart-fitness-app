import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'dashboard_page.dart';
import 'login_page.dart';

/// ============================================================
/// FORMA AI - Model Inputs Page
/// ============================================================
/// Second part of onboarding. It collects the values that are sent to
/// POST /api/v1/rec/recommend but are not part of the body-info screen:
///
/// - training_days
/// - meals_per_day
/// - fitness_level
/// - minimum_budget / maximum_budget / currency
///
/// Everything is saved in SharedPreferences inside `onboarding_profile`, so
/// it is pre-filled next time and used by ApiService.ensurePlan().
/// ============================================================

class ModelInputsPage extends StatefulWidget {
  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;
  final String? userId;
  final String? fullName;

  const ModelInputsPage({
    super.key,
    this.onLocaleChanged,
    this.onThemeChanged,
    this.userId,
    this.fullName,
  });

  @override
  State<ModelInputsPage> createState() => _ModelInputsPageState();
}

class _ModelInputsPageState extends State<ModelInputsPage> {
  static const Color neonGreen = Color(0xFF86FF3C);

  int _trainingDays = 3;
  int _mealsPerDay = 4;
  String _fitnessLevel = 'beginner';
  String _trainingLocation = 'gym';

  final TextEditingController _minimumBudgetController = TextEditingController(
    text: '0',
  );
  final TextEditingController _maximumBudgetController = TextEditingController(
    text: '200',
  );
  final TextEditingController _currencyController = TextEditingController(
    text: 'EGP',
  );

  bool _isSaving = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadSavedInputs();
  }

  @override
  void dispose() {
    _minimumBudgetController.dispose();
    _maximumBudgetController.dispose();
    _currencyController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedInputs() async {
    final profile = await ApiService.cachedProfile();

    if (!mounted) return;

    if (profile != null) {
      setState(() {
        final rawLoc =
            profile['training_location']?.toString().toLowerCase() ?? 'gym';
        _trainingLocation = rawLoc == 'home' ? 'home' : 'gym';
        final maxDays = _trainingLocation == 'home' ? 6 : 5;

        // Match the backend RecommendationRequest bounds.
        _trainingDays = _readInt(
          profile['training_days'],
          3,
        ).clamp(2, maxDays).toInt();
        _mealsPerDay = _readInt(
          profile['meals_per_day'],
          4,
        ).clamp(3, 6).toInt();

        final level = profile['fitness_level']?.toString().toLowerCase() ?? '';
        if (level == 'beginner' ||
            level == 'intermediate' ||
            level == 'advanced') {
          _fitnessLevel = level;
        }

        _minimumBudgetController.text = _readInt(
          profile['minimum_budget'],
          0,
        ).toString();
        _maximumBudgetController.text = _readInt(
          profile['maximum_budget'],
          200,
        ).toString();

        final currency = profile['currency']?.toString().trim() ?? '';
        if (currency.isNotEmpty) _currencyController.text = currency;
      });
    }

    if (!mounted) return;
    setState(() => _loaded = true);
  }

  static int _readInt(dynamic value, int fallback) {
    if (value is num) return value.round();
    final parsed = int.tryParse(value?.toString().trim() ?? '');
    return parsed ?? fallback;
  }

  Future<void> _saveAndGenerate() async {
    if (_isSaving) return;

    final minimumBudget =
        int.tryParse(_minimumBudgetController.text.trim()) ?? 0;
    final maximumBudget =
        int.tryParse(_maximumBudgetController.text.trim()) ?? 200;
    final currency = _currencyController.text.trim().isEmpty
        ? 'EGP'
        : _currencyController.text.trim().toUpperCase();

    if (maximumBudget <= minimumBudget) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            Localizations.localeOf(context).languageCode == 'ar'
                ? 'الحد الأقصى للميزانية لازم يكون أكبر من الحد الأدنى.'
                : 'Maximum budget must be greater than minimum budget.',
          ),
          backgroundColor: const Color(0xFFB00020),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    final profile = await ApiService.cachedProfile();
    final userId =
        widget.userId ??
        profile?['user_id']?.toString() ??
        await ApiService.userId();
    if (userId == null ||
        userId.isEmpty ||
        await ApiService.accessToken() == null ||
        profile == null ||
        !ApiService.profileHasMeasurements(profile)) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            Localizations.localeOf(context).languageCode == 'ar'
                ? 'سجّل دخول وكمّل بيانات الجسم الأول.'
                : 'Sign in and complete your body data first.',
          ),
          backgroundColor: const Color(0xFFB00020),
        ),
      );
      if (userId == null) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => LoginPage(
              onLocaleChanged: widget.onLocaleChanged,
              onThemeChanged: widget.onThemeChanged,
            ),
          ),
          (route) => false,
        );
      }
      return;
    }

    final maxDays = _trainingLocation == 'home' ? 6 : 5;
    final safeDays = _trainingDays.clamp(2, maxDays).toInt();

    final savedProfile = <String, dynamic>{
      ...profile,
      'user_id': userId,
      'training_location': _trainingLocation,
      'training_days': safeDays,
      'meals_per_day': _mealsPerDay,
      'fitness_level': _fitnessLevel,
      'minimum_budget': minimumBudget,
      'maximum_budget': maximumBudget,
      'currency': currency,
    };

    await ApiService.saveProfile(savedProfile);
    await ApiService.saveTrainingLocation(_trainingLocation);

    final fullName =
        widget.fullName ??
        savedProfile['full_name']?.toString() ??
        await ApiService.fullName() ??
        'Athlete';

    // Persist onboarding on the backend first; only then is the user
    // marked onboarded and the recommendation generated.
    final onboarding = await ApiService.completeOnboarding(
      userId: userId,
      fullName: fullName,
      age: _readInt(profile['age'], 0),
      gender: profile['gender']?.toString() ?? 'Male',
      weightKg: (profile['weight_kg'] as num).toDouble(),
      heightCm: (profile['height_cm'] as num).toDouble(),
      goal: profile['goal']?.toString() ?? 'Build Muscle',
      activityLevel: profile['activity_level']?.toString() ?? 'active',
      trainingLocation: _trainingLocation,
      trainingDays: safeDays,
    );
    if (!mounted) return;
    if (!onboarding.success) {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(onboarding.message),
          backgroundColor: const Color(0xFFB00020),
        ),
      );
      return;
    }

    final age = _readInt(profile['age'], 0);
    final weightKg = (profile['weight_kg'] as num).toDouble();
    final heightCm = (profile['height_cm'] as num).toDouble();
    final gender = profile['gender']?.toString() ?? 'Male';
    final goal = profile['goal']?.toString() ?? 'Build Muscle';

    var planReady = false;
    try {
      final recommendation =
          await ApiService.generateRecommendation(
            userId: userId,
            age: age,
            gender: gender,
            weightKg: weightKg,
            heightCm: heightCm,
            goal: goal,
            fitnessLevel: _fitnessLevel,
            trainingDays: safeDays,
            trainingLocation: _trainingLocation,
            mealsPerDay: _mealsPerDay,
            minimumBudget: minimumBudget,
            maximumBudget: maximumBudget,
            currency: currency,
          ).timeout(
            const Duration(seconds: 90),
            onTimeout: () => const ApiResult(
              success: false,
              message: 'Model request timed out',
            ),
          );
      planReady = recommendation.success;
    } catch (error) {
      debugPrint('[Model] request failed: $error');
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          Localizations.localeOf(context).languageCode == 'ar'
              ? (planReady
                    ? 'تم حفظ بياناتك وتوليد خطتك.'
                    : 'تم حفظ بياناتك، والخطة هتتولد لما السيرفر يرد.')
              : (planReady
                    ? 'Profile saved and your plan is ready.'
                    : 'Profile saved. Your plan will generate when the server responds.'),
        ),
        backgroundColor: const Color(0xFF1B5E20),
      ),
    );

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => DashboardPage(
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    final backgroundColor = isDark
        ? const Color(0xFF090909)
        : const Color(0xFFF5F8F5);
    final cardColor = isDark ? const Color(0xFF191919) : Colors.white;
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF111111);
    final secondaryTextColor = isDark
        ? const Color(0xFF909090)
        : const Color(0xFF68756C);
    final inactiveProgressColor = isDark
        ? const Color(0xFF292929)
        : const Color(0xFFD5DDD7);

    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildBackButton(primaryTextColor, cardColor, isDark),

                      const SizedBox(height: 18),

                      Row(
                        children: List.generate(4, (index) {
                          return Expanded(
                            child: Container(
                              height: 3,
                              margin: EdgeInsets.only(
                                right: isArabic && index < 3 ? 7 : 0,
                                left: !isArabic && index < 3 ? 7 : 0,
                              ),
                              decoration: BoxDecoration(
                                color: neonGreen,
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: [
                                  BoxShadow(
                                    color: neonGreen.withValues(alpha: 0.35),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ),

                      const SizedBox(height: 30),

                      Text(
                        isArabic ? 'إعدادات الخطة' : 'Plan inputs',
                        textDirection: isArabic
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        style: TextStyle(
                          color: primaryTextColor,
                          fontSize: 29,
                          fontWeight: FontWeight.w900,
                          height: 1.1,
                        ),
                      ),

                      const SizedBox(height: 12),

                      Text(
                        isArabic
                            ? 'الأيام والوجبات والميزانية بتاعة الموديل'
                            : 'Days, meals and budget used by the AI model',
                        textDirection: isArabic
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        style: TextStyle(
                          color: secondaryTextColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),

                      const SizedBox(height: 28),

                      _buildLocationCard(
                        isArabic: isArabic,
                        cardColor: cardColor,
                        primaryTextColor: primaryTextColor,
                        secondaryTextColor: secondaryTextColor,
                      ),

                      const SizedBox(height: 14),

                      _buildStepCard(
                        title: isArabic ? 'أيام التمرين' : 'TRAINING DAYS',
                        value: '$_trainingDays',
                        unit: isArabic ? 'أيام/أسبوع' : 'days/week',
                        hint: isArabic
                            ? 'عدد الأيام اللي الموديل هيخطط لها'
                            : 'How many days the model should plan',
                        valueDouble: _trainingDays
                            .clamp(2, _trainingLocation == 'home' ? 6 : 5)
                            .toDouble(),
                        min: 2,
                        max: _trainingLocation == 'home' ? 6 : 5,
                        cardColor: cardColor,
                        primaryTextColor: primaryTextColor,
                        secondaryTextColor: secondaryTextColor,
                        inactiveProgressColor: inactiveProgressColor,
                        onChanged: (value) {
                          setState(() => _trainingDays = value.round());
                        },
                      ),

                      const SizedBox(height: 14),

                      _buildStepCard(
                        title: isArabic ? 'وجبات اليوم' : 'MEALS PER DAY',
                        value: '$_mealsPerDay',
                        unit: isArabic ? 'وجبات' : 'meals',
                        hint: isArabic
                            ? 'عدد الوجبات في الخطة الغذائية'
                            : 'Meals included in the nutrition plan',
                        valueDouble: _mealsPerDay.toDouble(),
                        min: 3,
                        max: 6,
                        cardColor: cardColor,
                        primaryTextColor: primaryTextColor,
                        secondaryTextColor: secondaryTextColor,
                        inactiveProgressColor: inactiveProgressColor,
                        onChanged: (value) {
                          setState(() => _mealsPerDay = value.round());
                        },
                      ),

                      const SizedBox(height: 14),

                      _buildLevelCard(
                        isArabic: isArabic,
                        cardColor: cardColor,
                        primaryTextColor: primaryTextColor,
                        secondaryTextColor: secondaryTextColor,
                      ),

                      const SizedBox(height: 14),

                      _buildBudgetCard(
                        isArabic: isArabic,
                        cardColor: cardColor,
                        primaryTextColor: primaryTextColor,
                        secondaryTextColor: secondaryTextColor,
                      ),

                      const SizedBox(height: 30),

                      _buildSaveButton(isArabic, primaryTextColor),

                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBackButton(
    Color primaryTextColor,
    Color cardColor,
    bool isDark,
  ) {
    return Align(
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: 42,
        height: 42,
        child: IconButton(
          onPressed: () => Navigator.pop(context),
          padding: EdgeInsets.zero,
          icon: const Icon(
            Icons.chevron_left,
            textDirection: TextDirection.ltr,
            size: 27,
          ),
          color: primaryTextColor,
          style: IconButton.styleFrom(
            backgroundColor: cardColor,
            side: BorderSide(
              color: isDark ? const Color(0xFF292929) : const Color(0xFFDCE5DD),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepCard({
    required String title,
    required String value,
    required String unit,
    required String hint,
    required double valueDouble,
    required double min,
    required double max,
    required Color cardColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
    required Color inactiveProgressColor,
    required ValueChanged<double> onChanged,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: inactiveProgressColor.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: secondaryTextColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$value $unit',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  color: primaryTextColor,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Slider(
            value: valueDouble,
            min: min,
            max: max,
            divisions: (max - min).round(),
            label: value,
            activeColor: neonGreen,
            inactiveColor: inactiveProgressColor,
            onChanged: onChanged,
          ),
          Text(
            hint,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: secondaryTextColor, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationCard({
    required bool isArabic,
    required Color cardColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
  }) {
    Widget choice(String value, String label, IconData icon) {
      final selected = _trainingLocation == value;
      return Expanded(
        child: GestureDetector(
          onTap: () {
            setState(() {
              _trainingLocation = value;
              if (value == 'gym' && _trainingDays > 5) {
                _trainingDays = 5;
              }
            });
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
            decoration: BoxDecoration(
              color: selected
                  ? neonGreen.withValues(alpha: 0.16)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected
                    ? neonGreen
                    : secondaryTextColor.withValues(alpha: 0.35),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected ? neonGreen : secondaryTextColor,
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? neonGreen : primaryTextColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cardColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isArabic ? 'مكان التمرين' : 'TRAINING LOCATION',
            style: TextStyle(
              color: secondaryTextColor,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              choice('gym', isArabic ? 'الجيم' : 'Gym', Icons.fitness_center),
              const SizedBox(width: 10),
              choice('home', isArabic ? 'المنزل' : 'Home', Icons.home_rounded),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLevelCard({
    required bool isArabic,
    required Color cardColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
  }) {
    final labels = <String, String>{
      'beginner': isArabic ? 'مبتدئ' : 'Beginner',
      'intermediate': isArabic ? 'متوسط' : 'Intermediate',
      'advanced': isArabic ? 'متقدم' : 'Advanced',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cardColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isArabic ? 'مستوى التمرين' : 'FITNESS LEVEL',
            style: TextStyle(
              color: secondaryTextColor,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          DropdownButton<String>(
            value: _fitnessLevel,
            isExpanded: true,
            underline: const SizedBox(),
            dropdownColor: cardColor,
            icon: const Icon(Icons.keyboard_arrow_down, color: neonGreen),
            items: labels.keys.map((key) {
              return DropdownMenuItem<String>(
                value: key,
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    labels[key] ?? key,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: primaryTextColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              );
            }).toList(),
            onChanged: (value) {
              if (value == null) return;
              setState(() => _fitnessLevel = value);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetCard({
    required bool isArabic,
    required Color cardColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
  }) {
    InputDecoration decoration(String label) {
      return InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: secondaryTextColor, fontSize: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: secondaryTextColor.withValues(alpha: .4),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: neonGreen),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cardColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isArabic ? 'ميزانية الأكل اليومية' : 'DAILY FOOD BUDGET',
            style: TextStyle(
              color: secondaryTextColor,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _minimumBudgetController,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: primaryTextColor, fontSize: 14),
                  decoration: decoration(isArabic ? 'الحد الأدنى' : 'Minimum'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _maximumBudgetController,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: primaryTextColor, fontSize: 14),
                  decoration: decoration(isArabic ? 'الحد الأقصى' : 'Maximum'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _currencyController,
            textCapitalization: TextCapitalization.characters,
            style: TextStyle(color: primaryTextColor, fontSize: 14),
            decoration: decoration(isArabic ? 'العملة' : 'Currency'),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveButton(bool isArabic, Color primaryTextColor) {
    return SizedBox(
      width: double.infinity,
      height: 62,
      child: ElevatedButton(
        onPressed: _isSaving || !_loaded ? null : _saveAndGenerate,
        style: ElevatedButton.styleFrom(
          backgroundColor: neonGreen,
          foregroundColor: Colors.black,
          disabledBackgroundColor: neonGreen.withValues(alpha: 0.45),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        child: Text(
          isArabic ? 'توليد الخطة' : 'Generate plan',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
        ),
      ),
    );
  }
}
