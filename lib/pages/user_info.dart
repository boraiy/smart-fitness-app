import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'model_inputs_page.dart';
/// ============================================================
/// FIT PRO - User Info Page
/// ============================================================
/// Onboarding:
/// Step 1 → Body information
/// Step 2 → Gender
/// Step 3 → Goal
///
/// Supports:
/// - Dark Mode / Light Mode
/// - Arabic / English
/// - RTL / LTR
/// - Responsive Design
/// - Working sliders
/// - Working Continue button
/// - Final Step → Dashboard
/// ============================================================

class UserInfoPage extends StatefulWidget {
  // ==========================================================
  // Callbacks
  // ==========================================================

  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;

  final String? userId;
  final String? fullName;
  final String? email;
  final String? phone;

  const UserInfoPage({
    super.key,
    this.onLocaleChanged,
    this.onThemeChanged,
    this.userId,
    this.fullName,
    this.email,
    this.phone,
  });

  @override
  State<UserInfoPage> createState() => _UserInfoPageState();
}

/// ============================================================
/// User Info State
/// ============================================================

class _UserInfoPageState extends State<UserInfoPage> {
  // ==========================================================
  // Main Color
  // ==========================================================

  static const Color neonGreen = Color(0xFF72FF00);

  // ==========================================================
  // Current Step
  // ==========================================================

  int _currentStep = 0;

  // ==========================================================
  // Body Values
  // ==========================================================

  double _height = 175;
  double _weight = 75;
  double _age = 26;

  // ==========================================================
  // Gender
  // ==========================================================

  String _gender = 'Male';

  // ==========================================================
  // Goal
  // ==========================================================

  String _goal = 'Build Muscle';

  // ==========================================================
  // Saving State
  // ==========================================================

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadSavedAnswers();
  }

  /// Re-opening this screen from Home should show the saved answers instead
  /// of resetting the sliders to the demo values.
  Future<void> _loadSavedAnswers() async {
    final profile = await ApiService.cachedProfile();
    if (!mounted || profile == null) return;

    setState(() {
      _height = ((profile['height_cm'] as num?)?.toDouble() ?? _height)
          .clamp(140.0, 220.0)
          .toDouble();
      _weight = ((profile['weight_kg'] as num?)?.toDouble() ?? _weight)
          .clamp(40.0, 150.0)
          .toDouble();
      _age = ((profile['age'] as num?)?.toDouble() ?? _age)
          .clamp(13.0, 80.0)
          .toDouble();

      final savedGender =
          profile['gender']?.toString().toLowerCase() ?? '';
      if (savedGender == 'female') _gender = 'Female';
      if (savedGender == 'male') _gender = 'Male';

      final savedGoal =
          profile['goal']?.toString().toLowerCase() ?? '';
      if (savedGoal.contains('lose') || savedGoal == 'cutting') {
        _goal = 'Lose Weight';
      } else if (savedGoal.contains('build') ||
          savedGoal.contains('muscle') ||
          savedGoal == 'bulking') {
        _goal = 'Build Muscle';
      } else if (savedGoal.contains('endur')) {
        _goal = 'Endurance';
      } else if (savedGoal.contains('flex')) {
        _goal = 'Flexibility';
      }
    });
  }

  // ==========================================================
  // Finish Onboarding
  // ==========================================================

  Future<void> _finishOnboarding() async {
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
    });

    // Auth is disabled for now. Use the guest id (or an existing session) so
    // the onboarding data still reaches the model.
    final userId =
        widget.userId ?? await ApiService.userId() ?? ApiService.guestUserId;

    final fullName =
        widget.fullName ?? await ApiService.fullName() ?? 'Guest Athlete';

    debugPrint('[Onboarding] user=$userId name=$fullName');
    debugPrint(
      '[Onboarding] body data: age=${_age.round()}, '
      'gender=$_gender, weight=${_weight}kg, '
      'height=${_height}cm, goal=$_goal',
    );

    // Keep the answers so the next screen can pre-fill and so the dashboard
    // can rebuild the plan on next launch. Existing extra inputs (days,
    // meals, budget) are preserved by the spread below.
    final previousProfile = await ApiService.cachedProfile();
    await ApiService.saveProfile({
      ...?previousProfile,
      'user_id': userId,
      'age': _age.round(),
      'gender': _gender,
      'weight_kg': _weight,
      'height_cm': _height,
      'goal': _goal,
      'activity_level': 'active',
    });

    if (!mounted) return;

    // The rest of the model inputs live on their own screen so the body data
    // screen stays short. The model is called once, after both steps.
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ModelInputsPage(
          userId: userId,
          fullName: fullName,
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
    );
  }

  // ==========================================================
  // Build
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    final locale = Localizations.localeOf(context);

    final isArabic =
        locale.languageCode == 'ar';

    // ========================================================
    // Dynamic Colors
    // ========================================================

    final backgroundColor = isDark
        ? const Color(0xFF090909)
        : const Color(0xFFF5F8F5);

    final cardColor = isDark
        ? const Color(0xFF191919)
        : Colors.white;

    final primaryTextColor = isDark
        ? Colors.white
        : const Color(0xFF111111);

    final secondaryTextColor = isDark
        ? const Color(0xFF707070)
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
              physics:
              const BouncingScrollPhysics(),

              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                  constraints.maxHeight,
                ),

                child: Padding(
                  padding:
                  const EdgeInsets.fromLTRB(
                    20,
                    20,
                    20,
                    12,
                  ),

                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,

                    children: [
                      // ==================================================
                      // BACK BUTTON
                      // ==================================================

                      Align(
                        alignment:
                        Alignment.centerLeft,

                        child: SizedBox(
                          width: 42,
                          height: 42,

                          child: IconButton(
                            onPressed: () {
                              if (_currentStep > 0) {
                                setState(() {
                                  _currentStep--;
                                });
                              } else {
                                Navigator.pop(
                                  context,
                                );
                              }
                            },

                            padding:
                            EdgeInsets.zero,

                            icon: const Icon(
                              Icons.chevron_left,
                              textDirection:
                              TextDirection.ltr,
                              size: 27,
                            ),

                            color:
                            primaryTextColor,

                            style:
                            IconButton.styleFrom(
                              backgroundColor:
                              cardColor,

                              side:
                              BorderSide(
                                color: isDark
                                    ? const Color(
                                  0xFF292929,
                                )
                                    : const Color(
                                  0xFFDCE5DD,
                                ),
                              ),

                              shape:
                              RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius
                                    .circular(
                                  12,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      // ==================================================
                      // PROGRESS
                      // ==================================================

                      _buildProgress(
                        inactiveProgressColor:
                        inactiveProgressColor,
                      ),

                      const SizedBox(height: 34),

                      // ==================================================
                      // CURRENT STEP
                      // ==================================================

                      if (_currentStep == 0)
                        _buildBodyStep(
                          isDark: isDark,
                          isArabic: isArabic,
                          cardColor: cardColor,
                          primaryTextColor:
                          primaryTextColor,
                          secondaryTextColor:
                          secondaryTextColor,
                        )
                      else if (_currentStep == 1)
                        _buildGenderStep(
                          isDark: isDark,
                          isArabic: isArabic,
                          cardColor: cardColor,
                          primaryTextColor:
                          primaryTextColor,
                          secondaryTextColor:
                          secondaryTextColor,
                        )
                      else
                        _buildGoalStep(
                          isDark: isDark,
                          isArabic: isArabic,
                          cardColor: cardColor,
                          primaryTextColor:
                          primaryTextColor,
                          secondaryTextColor:
                          secondaryTextColor,
                        ),

                      // ==================================================
                      // SPACE
                      // ==================================================

                      const SizedBox(height: 30),

                      // ==================================================
                      // CONTINUE / LET'S GO BUTTON
                      // ==================================================

                      _buildContinueButton(
                        isArabic: isArabic,
                      ),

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

  // ==========================================================
  // Progress Bar
  // ==========================================================

  Widget _buildProgress({
    required Color inactiveProgressColor,
  }) {
    return Row(
      children: [
        Expanded(
          child: _progressLine(
            active: _currentStep >= 0,
            inactiveColor:
            inactiveProgressColor,
          ),
        ),

        const SizedBox(width: 7),

        Expanded(
          child: _progressLine(
            active: _currentStep >= 1,
            inactiveColor:
            inactiveProgressColor,
          ),
        ),

        const SizedBox(width: 7),

        Expanded(
          child: _progressLine(
            active: _currentStep >= 2,
            inactiveColor:
            inactiveProgressColor,
          ),
        ),
      ],
    );
  }

  Widget _progressLine({
    required bool active,
    required Color inactiveColor,
  }) {
    return Container(
      height: 3,

      decoration: BoxDecoration(
        color: active
            ? neonGreen
            : inactiveColor,

        borderRadius:
        BorderRadius.circular(10),

        boxShadow: active
            ? [
          BoxShadow(
            color:
            neonGreen.withValues(
              alpha: 0.35,
            ),
            blurRadius: 6,
          ),
        ]
            : null,
      ),
    );
  }

  // ==========================================================
  // STEP 1 - BODY
  // ==========================================================

  Widget _buildBodyStep({
    required bool isDark,
    required bool isArabic,
    required Color cardColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
  }) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,

      children: [
        Text(
          isArabic
              ? 'جسمك'
              : 'Your Body',

          textDirection: isArabic
              ? TextDirection.rtl
              : TextDirection.ltr,

          style: TextStyle(
            color: primaryTextColor,
            fontSize: 29,
            fontWeight:
            FontWeight.w900,
            height: 1.1,
          ),
        ),

        const SizedBox(height: 12),

        Text(
          isArabic
              ? 'ساعدنا في تخصيص تجربتك'
              : 'Help us personalize your experience',

          textDirection: isArabic
              ? TextDirection.rtl
              : TextDirection.ltr,

          style: TextStyle(
            color: secondaryTextColor,
            fontSize: 14,
            fontWeight:
            FontWeight.w500,
          ),
        ),

        const SizedBox(height: 28),

        // ======================================================
        // HEIGHT
        // ======================================================

        _buildSliderCard(
          title: isArabic
              ? 'الطول'
              : 'HEIGHT',

          valueText:
          '${_height.round()}',

          unit: isArabic
              ? 'سم'
              : 'cm',

          value: _height,

          min: 140,
          max: 220,

          cardColor: cardColor,

          primaryTextColor:
          primaryTextColor,

          secondaryTextColor:
          secondaryTextColor,

          onChanged: (value) {
            setState(() {
              _height = value;
            });
          },
        ),

        const SizedBox(height: 14),

        // ======================================================
        // WEIGHT
        // ======================================================

        _buildSliderCard(
          title: isArabic
              ? 'الوزن'
              : 'WEIGHT',

          valueText:
          '${_weight.round()}',

          unit: isArabic
              ? 'كجم'
              : 'kg',

          value: _weight,

          min: 40,
          max: 150,

          cardColor: cardColor,

          primaryTextColor:
          primaryTextColor,

          secondaryTextColor:
          secondaryTextColor,

          onChanged: (value) {
            setState(() {
              _weight = value;
            });
          },
        ),

        const SizedBox(height: 14),

        // ======================================================
        // AGE
        // ======================================================

        _buildSliderCard(
          title: isArabic
              ? 'العمر'
              : 'AGE',

          valueText:
          '${_age.round()}',

          unit: '',

          value: _age,

          min: 13,
          max: 80,

          cardColor: cardColor,

          primaryTextColor:
          primaryTextColor,

          secondaryTextColor:
          secondaryTextColor,

          onChanged: (value) {
            setState(() {
              _age = value;
            });
          },
        ),
      ],
    );
  }

  // ==========================================================
  // Slider Card
  // ==========================================================

  Widget _buildSliderCard({
    required String title,
    required String valueText,
    required String unit,
    required double value,
    required double min,
    required double max,
    required Color cardColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
    required ValueChanged<double> onChanged,
  }) {
    return Container(
      width: double.infinity,

      padding:
      const EdgeInsets.fromLTRB(
        20,
        20,
        20,
        12,
      ),

      decoration: BoxDecoration(
        color: cardColor,

        borderRadius:
        BorderRadius.circular(22),

        border: Border.all(
          color: Colors.white
              .withValues(
            alpha: 0.025,
          ),
        ),
      ),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          Row(
            mainAxisAlignment:
            MainAxisAlignment
                .spaceBetween,

            crossAxisAlignment:
            CrossAxisAlignment.center,

            children: [
              Text(
                title,

                style: TextStyle(
                  color:
                  secondaryTextColor,
                  fontSize: 13,
                  fontWeight:
                  FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),

              Row(
                crossAxisAlignment:
                CrossAxisAlignment.end,

                children: [
                  Text(
                    valueText,

                    style:
                    const TextStyle(
                      color: neonGreen,
                      fontSize: 23,
                      fontWeight:
                      FontWeight.w900,
                    ),
                  ),

                  if (unit.isNotEmpty) ...[
                    const SizedBox(width: 5),

                    Padding(
                      padding:
                      const EdgeInsets.only(
                        bottom: 2,
                      ),

                      child: Text(
                        unit,

                        style:
                        const TextStyle(
                          color: neonGreen,
                          fontSize: 13,
                          fontWeight:
                          FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),

          const SizedBox(height: 10),

          SliderTheme(
            data:
            SliderTheme.of(context)
                .copyWith(
              activeTrackColor:
              neonGreen,

              inactiveTrackColor:
              const Color(
                0xFF555555,
              ),

              thumbColor:
              neonGreen,

              overlayColor:
              neonGreen.withValues(
                alpha: 0.12,
              ),

              trackHeight: 4,

              thumbShape:
              const RoundSliderThumbShape(
                enabledThumbRadius: 8,
              ),

              overlayShape:
              const RoundSliderOverlayShape(
                overlayRadius: 16,
              ),
            ),

            child: Slider(
              value: value,
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),

          // ====================================================
          // MIN / MAX VALUES
          // ====================================================

          Row(
            mainAxisAlignment:
            MainAxisAlignment
                .spaceBetween,

            children: [
              Text(
                '${min.round()}',

                style: TextStyle(
                  color:
                  secondaryTextColor,
                  fontSize: 10,
                  fontWeight:
                  FontWeight.w600,
                ),
              ),

              Text(
                '${max.round()}',

                style: TextStyle(
                  color:
                  secondaryTextColor,
                  fontSize: 10,
                  fontWeight:
                  FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // STEP 2 - GENDER
  // ==========================================================

  Widget _buildGenderStep({
    required bool isDark,
    required bool isArabic,
    required Color cardColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
  }) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,

      children: [
        Text(
          isArabic
              ? 'الجنس'
              : 'Gender',

          textDirection: isArabic
              ? TextDirection.rtl
              : TextDirection.ltr,

          style: TextStyle(
            color: primaryTextColor,
            fontSize: 29,
            fontWeight:
            FontWeight.w900,
          ),
        ),

        const SizedBox(height: 12),

        Text(
          isArabic
              ? 'يساعدنا ذلك في تحديد أهداف السعرات الحرارية الخاصة بك'
              : 'This helps calibrate your calorie targets',

          textDirection: isArabic
              ? TextDirection.rtl
              : TextDirection.ltr,

          style: TextStyle(
            color: secondaryTextColor,
            fontSize: 14,
            fontWeight:
            FontWeight.w500,
          ),
        ),

        const SizedBox(height: 28),

        Row(
          children: [
            Expanded(
              child: _buildGenderCard(
                isSelected:
                _gender == 'Male',

                emoji: '♂️',

                title: isArabic
                    ? 'ذكر'
                    : 'Male',

                cardColor:
                cardColor,

                primaryTextColor:
                primaryTextColor,

                onTap: () {
                  setState(() {
                    _gender = 'Male';
                  });
                },
              ),
            ),

            const SizedBox(width: 16),

            Expanded(
              child: _buildGenderCard(
                isSelected:
                _gender == 'Female',

                emoji: '♀️',

                title: isArabic
                    ? 'أنثى'
                    : 'Female',

                cardColor:
                cardColor,

                primaryTextColor:
                primaryTextColor,

                onTap: () {
                  setState(() {
                    _gender = 'Female';
                  });
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ==========================================================
  // Gender Card
  // ==========================================================

  Widget _buildGenderCard({
    required bool isSelected,
    required String emoji,
    required String title,
    required Color cardColor,
    required Color primaryTextColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,

      child: AnimatedContainer(
        duration:
        const Duration(
          milliseconds: 180,
        ),

        height: 162,

        decoration: BoxDecoration(
          color: isSelected
              ? neonGreen.withValues(
            alpha: 0.12,
          )
              : cardColor,

          borderRadius:
          BorderRadius.circular(23),

          border: Border.all(
            color: isSelected
                ? neonGreen
                : Colors.transparent,

            width:
            isSelected ? 2 : 1,
          ),
        ),

        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,

          children: [
            Text(
              emoji,

              style:
              const TextStyle(
                fontSize: 42,
              ),
            ),

            const SizedBox(height: 17),

            Text(
              title,

              style: TextStyle(
                color: isSelected
                    ? neonGreen
                    : primaryTextColor,

                fontSize: 14,

                fontWeight:
                FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // STEP 3 - GOAL
  // ==========================================================

  Widget _buildGoalStep({
    required bool isDark,
    required bool isArabic,
    required Color cardColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
  }) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,

      children: [
        Text(
          isArabic
              ? 'هدفك'
              : 'Your Goal',

          textDirection: isArabic
              ? TextDirection.rtl
              : TextDirection.ltr,

          style: TextStyle(
            color: primaryTextColor,
            fontSize: 29,
            fontWeight:
            FontWeight.w900,
          ),
        ),

        const SizedBox(height: 12),

        Text(
          isArabic
              ? 'اختر الهدف الذي تريد تحقيقه'
              : 'Choose the goal you want to achieve',

          textDirection: isArabic
              ? TextDirection.rtl
              : TextDirection.ltr,

          style: TextStyle(
            color: secondaryTextColor,
            fontSize: 14,
            fontWeight:
            FontWeight.w500,
          ),
        ),

        const SizedBox(height: 24),

        Row(
          children: [
            Expanded(
              child: _buildGoalCard(
                goal: 'Lose Weight',
                emoji: '🔥',
                title: isArabic
                    ? 'خسارة الوزن'
                    : 'Lose Weight',
                cardColor: cardColor,
                primaryTextColor:
                primaryTextColor,
              ),
            ),

            const SizedBox(width: 16),

            Expanded(
              child: _buildGoalCard(
                goal: 'Build Muscle',
                emoji: '💪',
                title: isArabic
                    ? 'بناء العضلات'
                    : 'Build Muscle',
                cardColor: cardColor,
                primaryTextColor:
                primaryTextColor,
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        Row(
          children: [
            Expanded(
              child: _buildGoalCard(
                goal: 'Endurance',
                emoji: '🏃',
                title: isArabic
                    ? 'التحمل'
                    : 'Endurance',
                cardColor: cardColor,
                primaryTextColor:
                primaryTextColor,
              ),
            ),

            const SizedBox(width: 16),

            Expanded(
              child: _buildGoalCard(
                goal: 'Flexibility',
                emoji: '🧘',
                title: isArabic
                    ? 'المرونة'
                    : 'Flexibility',
                cardColor: cardColor,
                primaryTextColor:
                primaryTextColor,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ==========================================================
  // Goal Card
  // ==========================================================

  Widget _buildGoalCard({
    required String goal,
    required String emoji,
    required String title,
    required Color cardColor,
    required Color primaryTextColor,
  }) {
    final isSelected =
        _goal == goal;

    return GestureDetector(
      onTap: () {
        setState(() {
          _goal = goal;
        });
      },

      child: AnimatedContainer(
        duration:
        const Duration(
          milliseconds: 180,
        ),

        height: 145,

        decoration: BoxDecoration(
          color: isSelected
              ? neonGreen.withValues(
            alpha: 0.12,
          )
              : cardColor,

          borderRadius:
          BorderRadius.circular(24),

          border: Border.all(
            color: isSelected
                ? neonGreen
                : Colors.transparent,

            width:
            isSelected ? 2 : 1,
          ),
        ),

        child: Column(
          mainAxisAlignment:
          MainAxisAlignment.center,

          children: [
            Text(
              emoji,

              style:
              const TextStyle(
                fontSize: 38,
              ),
            ),

            const SizedBox(height: 14),

            Text(
              title,

              textAlign:
              TextAlign.center,

              style: TextStyle(
                color: isSelected
                    ? neonGreen
                    : primaryTextColor,

                fontSize: 13,

                fontWeight:
                FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // Continue / Final Button
  // ==========================================================

  Widget _buildContinueButton({
    required bool isArabic,
  }) {
    final isLastStep =
        _currentStep == 2;

    return SizedBox(
      width: double.infinity,

      height: 60,

      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius:
          BorderRadius.circular(18),

          boxShadow: [
            BoxShadow(
              color:
              neonGreen.withValues(
                alpha: 0.22,
              ),

              blurRadius: 24,

              spreadRadius: 1,

              offset:
              const Offset(0, 8),
            ),
          ],
        ),

        child: ElevatedButton(
          onPressed: _isSaving
              ? null
              : () {
            // ==================================================
            // STEP 1 → STEP 2
            // ==================================================

            if (_currentStep == 0) {
              setState(() {
                _currentStep = 1;
              });

              return;
            }

            // ==================================================
            // STEP 2 → STEP 3
            // ==================================================

            if (_currentStep == 1) {
              setState(() {
                _currentStep = 2;
              });

              return;
            }

            // ==================================================
            // STEP 3 → SAVE PROFILE → DASHBOARD
            // ==================================================

            if (isLastStep) {
              _finishOnboarding();
            }
          },

          style:
          ElevatedButton.styleFrom(
            backgroundColor:
            neonGreen,

            foregroundColor:
            Colors.black,

            elevation: 0,

            shape:
            RoundedRectangleBorder(
              borderRadius:
              BorderRadius.circular(
                18,
              ),
            ),
          ),

          child: _isSaving
              ? const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: Colors.black,
            ),
          )
              : Text(
            isLastStep
                ? (isArabic
                ? 'هيا بنا! 🚀'
                : "Let's Go! 🚀")
                : (isArabic
                ? 'متابعة →'
                : 'Continue →'),

            textDirection:
            isArabic
                ? TextDirection.rtl
                : TextDirection.ltr,

            style:
            const TextStyle(
              color: Colors.black,

              fontSize: 15,

              fontWeight:
              FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}