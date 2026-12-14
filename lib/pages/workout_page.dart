import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/fitness_plan.dart';
import '../widgets/exercise_video_dialog.dart';
import 'dashboard_page.dart';
import 'live_workout_page.dart';
import 'nutrition_page.dart';
import 'store_page.dart';
import 'user_info.dart';

/// ============================================================
/// FIT PRO - Main Color
/// ============================================================

const Color neonGreen = Color(0xFF72FF00);

/// ============================================================
/// Helper
/// ============================================================
/// دالة جاهزة لفتح صفحة التمرين من أي صفحة في التطبيق.
/// ============================================================

void openWorkoutPage(
    BuildContext context, {
      ValueChanged<Locale>? onLocaleChanged,
      VoidCallback? onThemeChanged,
    }) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => WorkoutPage(
        onLocaleChanged: onLocaleChanged,
        onThemeChanged: onThemeChanged,
      ),
    ),
  );
}

/// ============================================================
/// FIT PRO - Workout Page
/// ============================================================

class WorkoutPage extends StatefulWidget {
  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;

  const WorkoutPage({
    super.key,
    this.onLocaleChanged,
    this.onThemeChanged,
  });

  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

/// ============================================================
/// Workout State
/// ============================================================

class _WorkoutPageState extends State<WorkoutPage> {
  int _selectedExercise = 0;

  bool _isPlaying = false;

  /// ==========================================================
  /// Exercises (loaded from the backend / model plan)
  /// ==========================================================

  List<Map<String, dynamic>> _exercises = FitnessPlan.defaultExercises
      .map((item) => item.toUiMap(active: false))
      .toList(growable: true);

  String _exerciseSource = 'built-in';
  String _trainingLocation = 'gym';
  Map<String, dynamic>? _lastResult;

  @override
  void initState() {
    super.initState();
    _exercises.first['active'] = true;
    _loadExercises();
    _loadLastResult();
  }

  /// The plan returned by the model is the first source. If it does not carry
  /// exercises, ask the backend for the matching Home or Gym exercise catalogue.
  Future<void> _loadExercises() async {
    var location = await ApiService.cachedTrainingLocation();
    final planMap = await ApiService.ensurePlan();

    final planLoc =
        planMap?['training_location']?.toString().toLowerCase() ??
        (planMap?['assessment'] is Map
            ? (planMap!['assessment'] as Map)['training_location']
                  ?.toString()
                  .toLowerCase()
            : null);
    if (planLoc == 'home' || planLoc == 'gym') {
      location = planLoc!;
    }

    var items = planMap == null
        ? <ExerciseItem>[]
        : FitnessPlan.fromMap(planMap).exercises;
    var source = location == 'home' ? 'home model plan' : 'gym model plan';

    if (items.isEmpty) {
      if (location == 'home') {
        final homeResult = await ApiService.fetchHomeExercises();
        if (homeResult.success && homeResult.data != null) {
          items = FitnessPlan.parseExercises(homeResult.data);
          if (items.isNotEmpty) source = 'home catalog';
        }
      }
      if (items.isEmpty) {
        final result = await ApiService.fetchExercises();
        if (result.success && result.data != null) {
          items = FitnessPlan.parseExercises(result.data);
          if (items.isNotEmpty) {
            source = location == 'home' ? 'home backend' : 'gym backend';
          }
        }
      }
    }

    if (items.isEmpty) {
      items = FitnessPlan.defaultExercises;
      source = 'built-in';
    }

    if (!mounted) return;

    setState(() {
      _trainingLocation = location;
      _exercises = items
          .map((item) => item.toUiMap())
          .toList(growable: true);
      for (var i = 0; i < _exercises.length; i++) {
        _exercises[i]['active'] = i == 0;
      }
      _selectedExercise = 0;
      _exerciseSource = source;
    });
  }

  Future<void> _loadLastResult() async {
    final result = await ApiService.lastCvResult();
    if (!mounted || result == null) return;
    setState(() {
      _lastResult = result;
    });
  }

  /// ==========================================================
  /// Select Exercise
  /// ==========================================================

  void _selectExercise(int index) {
    setState(() {
      _selectedExercise = index;

      for (int i = 0; i < _exercises.length; i++) {
        _exercises[i]['active'] = i == index;
      }

      _isPlaying = false;
    });
  }

  /// ==========================================================
  /// Previous Exercise
  /// ==========================================================

  void _previousExercise() {
    if (_selectedExercise > 0) {
      _selectExercise(_selectedExercise - 1);
    }
  }

  /// ==========================================================
  /// Next Exercise
  /// ==========================================================

  void _nextExercise() {
    if (_selectedExercise < _exercises.length - 1) {
      _selectExercise(_selectedExercise + 1);
    }
  }

  /// ==========================================================
  /// Open Dashboard
  /// ==========================================================

  void _openDashboard() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => DashboardPage(
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
    );
  }

  /// ==========================================================
  /// Open Nutrition
  /// ==========================================================

  void _openNutrition() {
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

  /// ==========================================================
  /// Show YouTube Demo Video First, Then Open Live AI Camera
  /// ==========================================================

  String _resolveExerciseVideoUrl(Map<String, dynamic> exercise) {
    final existing = exercise['videoUrl']?.toString().trim() ?? '';
    if (existing.isNotEmpty) return existing;
    return ExerciseItem.resolveVideoUrl(
      exercise['name']?.toString() ?? '',
      exercise['cvExercise']?.toString() ?? '',
    );
  }

  Future<void> _openVideoDialogAndMaybeStart({int? index}) async {
    final idx = index ?? _selectedExercise;
    if (idx < 0 || idx >= _exercises.length) return;
    if (idx != _selectedExercise) {
      _selectExercise(idx);
    }

    final exercise = _exercises[idx];
    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';
    final name = isArabic
        ? exercise['arabicName'].toString()
        : exercise['name'].toString();
    final setsLabel = isArabic
        ? exercise['arabicSets'].toString()
        : exercise['sets'].toString();
    final videoUrl = _resolveExerciseVideoUrl(exercise);

    final shouldStart = await showExerciseVideoDialog(
      context,
      exerciseName: name,
      setsLabel: setsLabel,
      videoUrl: videoUrl,
      isArabic: isArabic,
      isHomeMode: _trainingLocation == 'home',
      showStartCameraButton: true,
    );

    if (shouldStart == true && mounted) {
      _startLiveTrackingFor(exercise);
    }
  }

  Future<void> _openLiveTracking() => _openVideoDialogAndMaybeStart();

  void _startLiveTrackingFor(Map<String, dynamic> exercise) {
    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';

    final rawKey = exercise['cvExercise']?.toString();
    final exerciseKey =
        ExerciseItem.normaliseCvKey(rawKey) ??
        ExerciseItem.inferCvKey(
          exercise['name']?.toString() ?? '',
        );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LiveWorkoutPage(
          exerciseKey: exerciseKey,
          exerciseName: isArabic
              ? exercise['arabicName'].toString()
              : exercise['name'].toString(),
          isArabic: isArabic,
        ),
      ),
    ).then((_) => _loadLastResult());
  }

  /// ==========================================================
  /// Build
  /// ==========================================================

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';

    /// ========================================================
    /// Colors
    /// ========================================================

    final backgroundColor = isDark
        ? const Color(0xFF090A09)
        : const Color(0xFFF5F8F5);

    final cardColor = isDark
        ? const Color(0xFF191A19)
        : Colors.white;

    final secondaryTextColor = isDark
        ? Colors.white54
        : const Color(0xFF68756C);

    final borderColor = isDark
        ? const Color(0xFF2C302B)
        : const Color(0xFFDCE5DD);

    final currentExercise =
    _exercises[_selectedExercise];

    return Scaffold(
      backgroundColor: backgroundColor,

      /// ======================================================
      /// Bottom Navigation
      /// ======================================================

      bottomNavigationBar: _WorkoutBottomNavigation(
        isArabic: isArabic,
        isDark: isDark,
        selectedIndex: 1,
        secondaryTextColor: secondaryTextColor,

        /// Home
        onHomePressed: _openDashboard,

        /// Train
        /// الصفحة الحالية بالفعل هي WorkoutPage.
        onTrainPressed: () {},

        /// Nutrition
        onNutritionPressed: _openNutrition,

        /// Store
        onStorePressed: () {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => StorePage(
                onLocaleChanged: widget.onLocaleChanged,
                onThemeChanged: widget.onThemeChanged,
              ),
            ),
          );
        },

        /// Profile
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

      /// ======================================================
      /// Body
      /// ======================================================

      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),

          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,

            children: [
              /// ==================================================
              /// WORKOUT PREVIEW
              /// ==================================================

              _WorkoutPreview(
                isArabic: isArabic,
                isDark: isDark,

                exerciseName: isArabic
                    ? currentExercise['arabicName']
                    : currentExercise['name'],

                videoUrl: _resolveExerciseVideoUrl(currentExercise),

                isPlaying: _isPlaying,

                /// Back
                onBackPressed: () {
                  Navigator.pop(context);
                },

                /// Previous
                onPreviousPressed:
                _previousExercise,

                /// Play (YouTube Demo -> AI Camera)
                onPlayPressed: _openLiveTracking,

                /// Watch Demo
                onWatchVideoPressed: _openLiveTracking,

                /// Next
                onNextPressed:
                _nextExercise,
              ),

              /// ==================================================
              /// EXERCISE QUEUE
              /// ==================================================

              Padding(
                padding: const EdgeInsets.fromLTRB(
                  16,
                  20,
                  16,
                  24,
                ),

                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,

                  children: [
                    // ==================================================
                    // DATA SOURCE / LAST CV RESULT
                    // ==================================================

                    Text(
                      isArabic
                          ? 'التمارين من: $_exerciseSource • CV: ${_exercises[_selectedExercise]['cvExercise']}'
                          : 'Exercises from: $_exerciseSource • CV: ${_exercises[_selectedExercise]['cvExercise']}',

                      textDirection: isArabic
                          ? TextDirection.rtl
                          : TextDirection.ltr,

                      maxLines: 2,

                      overflow: TextOverflow.ellipsis,

                      style: const TextStyle(
                        color: neonGreen,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    if (_lastResult != null) ...[
                      const SizedBox(height: 10),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                        child: Text(
                          isArabic
                              ? 'آخر نتيجة AI: ${_lastResult!['reps'] ?? 0} تكرارات • جودة الأداء ${_lastResult!['form_score'] ?? 0}'
                              : 'Last AI session: ${_lastResult!['reps'] ?? 0} reps • '
                              'form ${_lastResult!['form_score'] ?? 0}',
                          textDirection: isArabic
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: secondaryTextColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 18),

                    Text(
                      isArabic
                          ? 'قائمة التمارين'
                          : 'Exercise Queue',

                      textDirection: isArabic
                          ? TextDirection.rtl
                          : TextDirection.ltr,

                      style: TextStyle(
                        color: isDark
                            ? Colors.white
                            : const Color(0xFF111111),

                        fontSize: 16,

                        fontWeight:
                        FontWeight.w900,
                      ),
                    ),

                    const SizedBox(height: 16),

                    /// ==================================================
                    /// Exercise Items
                    /// ==================================================

                    ...List.generate(
                      _exercises.length,
                          (index) {
                        final exercise =
                        _exercises[index];

                        return Padding(
                          padding:
                          const EdgeInsets.only(
                            bottom: 10,
                          ),

                          child:
                          _ExerciseQueueItem(
                            number: index + 1,

                            title: isArabic
                                ? exercise[
                            'arabicName']
                                : exercise['name'],

                            subtitle: '${isArabic
                                ? exercise[
                            'arabicSets']
                                : exercise['sets']} • ${exercise['cvExercise']}',

                            isActive:
                            index ==
                                _selectedExercise,

                            isDark: isDark,

                            cardColor:
                            cardColor,

                            borderColor:
                            borderColor,

                            primaryTextColor:
                            isDark
                                ? Colors.white
                                : const Color(
                              0xFF111111,
                            ),

                            secondaryTextColor:
                            secondaryTextColor,

                            isArabic:
                            isArabic,

                            onTap: () {
                              _selectExercise(
                                index,
                              );
                            },

                            onWatchVideo: () {
                              _openVideoDialogAndMaybeStart(
                                index: index,
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ============================================================
/// Workout Preview
/// ============================================================

class _WorkoutPreview extends StatelessWidget {
  final bool isArabic;
  final bool isDark;

  final String exerciseName;
  final String videoUrl;

  final bool isPlaying;

  final VoidCallback onBackPressed;
  final VoidCallback onPreviousPressed;
  final VoidCallback onPlayPressed;
  final VoidCallback onWatchVideoPressed;
  final VoidCallback onNextPressed;

  const _WorkoutPreview({
    required this.isArabic,
    required this.isDark,
    required this.exerciseName,
    required this.videoUrl,
    required this.isPlaying,
    required this.onBackPressed,
    required this.onPreviousPressed,
    required this.onPlayPressed,
    required this.onWatchVideoPressed,
    required this.onNextPressed,
  });

  @override
  Widget build(BuildContext context) {
    final thumbUrl = youtubeThumbnailUrl(videoUrl);
    return Container(
      height: 380,
      width: double.infinity,

      decoration: const BoxDecoration(
        color: Color(0xFF080909),
      ),

      child: Stack(
        children: [
          /// ======================================================
          /// Background Image (YouTube Thumbnail with Local Fallback)
          /// ======================================================

          Positioned.fill(
            child: Opacity(
              opacity: 0.50,

              child: thumbUrl != null
                  ? Image.network(
                      thumbUrl,
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                      errorBuilder: (_, _, _) => Image.asset(
                        'assets/images/cbum.png',
                        fit: BoxFit.cover,
                        alignment: Alignment.center,
                      ),
                    )
                  : Image.asset(
                      'assets/images/cbum.png',
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                    ),
            ),
          ),

          /// ======================================================
          /// Dark Overlay
          /// ======================================================

          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xE6000000),
                    Color(0x70000000),
                    Color(0xF0000000),
                  ],

                  begin:
                  Alignment.topCenter,

                  end:
                  Alignment.bottomCenter,
                ),
              ),
            ),
          ),

          /// ======================================================
          /// Fake AI Skeleton
          /// ======================================================

          Positioned.fill(
            child: CustomPaint(
              painter: _PosePainter(),
            ),
          ),

          /// ======================================================
          /// Back Button
          /// ======================================================

          Positioned(
            top: 14,
            left: 16,

            child: GestureDetector(
              onTap: onBackPressed,

              child: Container(
                width: 38,
                height: 38,

                decoration:
                BoxDecoration(
                  color:
                  Colors.black.withValues(
                    alpha: 0.45,
                  ),

                  borderRadius:
                  BorderRadius.circular(
                    12,
                  ),

                  border: Border.all(
                    color: Colors.white12,
                  ),
                ),

                child: const Icon(
                  Icons.chevron_left,
                  color: Colors.white,
                  size: 25,
                ),
              ),
            ),
          ),

          /// ======================================================
          /// AI Detection
          /// ======================================================

          Positioned(
            top: 48,
            left: 16,
            right: 16,

            /// Both badges share the available width instead of overlapping
            /// when the exercise name is long on a small screen.
            child: Row(
              textDirection: TextDirection.ltr,
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Flexible(
                  flex: 2,
                  child: _TopBadge(
                    text: isArabic
                        ? 'اكتشاف AI يعمل'
                        : 'AI DETECTION ON',
                    color: neonGreen,
                    fill: true,
                  ),
                ),

                const SizedBox(width: 8),

                Flexible(
                  flex: 3,
                  child: _TopBadge(
                    text: exerciseName,
                    color: Colors.white,
                    fill: true,
                    textDirection: isArabic
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                  ),
                ),
              ],
            ),
          ),

          /// ======================================================
          /// Reps
          /// ======================================================

          Positioned(
            left: 16,
            top: 152,

            child: Container(
              width: 73,
              height: 86,

              padding:
              const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),

              decoration:
              BoxDecoration(
                color:
                Colors.black.withValues(
                  alpha: 0.48,
                ),

                borderRadius:
                BorderRadius.circular(18),

                border: Border.all(
                  color: Colors.white12,
                ),
              ),

              child: Column(
                mainAxisSize:
                MainAxisSize.min,

                mainAxisAlignment:
                MainAxisAlignment.center,

                children: [
                  RichText(
                    textDirection:
                    TextDirection.ltr,

                    text: const TextSpan(
                      children: [
                        TextSpan(
                          text: '7',

                          style: TextStyle(
                            color:
                            Colors.white,

                            fontSize: 27,

                            fontWeight:
                            FontWeight.w900,
                          ),
                        ),

                        TextSpan(
                          text: '/10',

                          style: TextStyle(
                            color:
                            Colors.white54,

                            fontSize: 13,

                            fontWeight:
                            FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Text(
                    isArabic
                        ? 'تكرارات'
                        : 'Reps',

                    style:
                    const TextStyle(
                      color:
                      Colors.white38,

                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),
          ),

          /// ======================================================
          /// Form Score
          /// ======================================================

          Positioned(
            right: 16,
            top: 152,

            child: Container(
              width: 88,
              height: 86,

              padding:
              const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),

              decoration:
              BoxDecoration(
                color:
                Colors.black.withValues(
                  alpha: 0.48,
                ),

                borderRadius:
                BorderRadius.circular(18),

                border: Border.all(
                  color:
                  neonGreen.withValues(
                    alpha: 0.55,
                  ),
                ),
              ),

              child: Column(
                mainAxisSize:
                MainAxisSize.min,

                mainAxisAlignment:
                MainAxisAlignment.center,

                children: [
                  const Text(
                    '92',

                    style: TextStyle(
                      color: neonGreen,

                      fontSize: 27,

                      fontWeight:
                      FontWeight.w900,
                    ),
                  ),

                  Text(
                    isArabic
                        ? 'جودة الأداء'
                        : 'Form Score',

                    style:
                    const TextStyle(
                      color:
                      Colors.white38,

                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),
          ),

          /// ======================================================
          /// Controls
          /// ======================================================

          Positioned(
            bottom: 18,
            left: 16,
            right: 16,

            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: onWatchVideoPressed,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFFF3B30).withValues(alpha: 0.7),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.ondemand_video_rounded,
                          color: Color(0xFFFF3B30),
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            isArabic
                                ? 'فيديو التمرين'
                                : 'Watch Demo Video',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                Row(
                  mainAxisAlignment:
                  MainAxisAlignment.center,

                  children: [
                    _ControlButton(
                      icon:
                      Icons.skip_previous,

                      onTap:
                      onPreviousPressed,
                    ),

                    const SizedBox(width: 12),

                    GestureDetector(
                      onTap: onPlayPressed,

                      child: Container(
                        width: 60,
                        height: 60,

                        decoration:
                        BoxDecoration(
                          color: neonGreen,

                          borderRadius:
                          BorderRadius.circular(
                            18,
                          ),

                          boxShadow: [
                            BoxShadow(
                              color: neonGreen
                                  .withValues(
                                alpha: 0.25,
                              ),

                              blurRadius: 20,
                            ),
                          ],
                        ),

                        child: Icon(
                          isPlaying
                              ? Icons.pause
                              : Icons.play_arrow,

                          color: Colors.black,

                          size: 30,
                        ),
                      ),
                    ),

                    const SizedBox(width: 12),

                    _ControlButton(
                      icon: Icons.skip_next,

                      onTap:
                      onNextPressed,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// ============================================================
/// Top Badge
/// ============================================================

class _TopBadge extends StatelessWidget {
  final String text;
  final Color color;

  /// Fill the width given by a [Flexible] parent.
  final bool fill;
  final TextDirection textDirection;

  const _TopBadge({
    required this.text,
    required this.color,
    this.fill = false,
    this.textDirection = TextDirection.ltr,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: fill ? double.infinity : null,

      padding:
      const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 11,
      ),

      decoration:
      BoxDecoration(
        color:
        Colors.black.withValues(
          alpha: 0.52,
        ),

        borderRadius:
        BorderRadius.circular(18),

        border: Border.all(
          color: Colors.white12,
        ),
      ),

      child: Text(
        text,

        textDirection: textDirection,

        maxLines: 1,

        overflow: TextOverflow.ellipsis,

        style: TextStyle(
          color: color,

          fontSize: 11,

          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

/// ============================================================
/// Control Button
/// ============================================================

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _ControlButton({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,

      child: Container(
        width: 45,
        height: 45,

        decoration:
        BoxDecoration(
          color:
          Colors.white.withValues(
            alpha: 0.10,
          ),

          borderRadius:
          BorderRadius.circular(13),

          border: Border.all(
            color: Colors.white12,
          ),
        ),

        child: Icon(
          icon,
          color: Colors.white,
          size: 20,
        ),
      ),
    );
  }
}

/// ============================================================
/// Pose Painter
/// ============================================================

class _PosePainter extends CustomPainter {
  @override
  void paint(
      Canvas canvas,
      Size size,
      ) {
    final paint = Paint()
      ..color = neonGreen
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final pointPaint = Paint()
      ..color = neonGreen
      ..style = PaintingStyle.fill;

    final centerX =
        size.width / 2;

    /// Head
    canvas.drawCircle(
      Offset(
        centerX,
        78,
      ),
      18,
      paint,
    );

    /// Body
    final shoulder = Offset(
      centerX,
      118,
    );

    final hip = Offset(
      centerX,
      208,
    );

    canvas.drawLine(
      shoulder,
      hip,
      paint,
    );

    /// Left Arm
    final leftShoulder =
    Offset(
      centerX - 1,
      118,
    );

    final leftElbow =
    Offset(
      centerX - 47,
      148,
    );

    final leftHand =
    Offset(
      centerX - 72,
      220,
    );

    canvas.drawLine(
      leftShoulder,
      leftElbow,
      paint,
    );

    canvas.drawLine(
      leftElbow,
      leftHand,
      paint,
    );

    /// Right Arm
    final rightShoulder =
    Offset(
      centerX + 1,
      118,
    );

    final rightElbow =
    Offset(
      centerX + 47,
      148,
    );

    final rightHand =
    Offset(
      centerX + 72,
      220,
    );

    canvas.drawLine(
      rightShoulder,
      rightElbow,
      paint,
    );

    canvas.drawLine(
      rightElbow,
      rightHand,
      paint,
    );

    /// Left Leg
    final leftHip =
    Offset(
      centerX - 4,
      208,
    );

    final leftKnee =
    Offset(
      centerX - 41,
      294,
    );

    final leftFoot =
    Offset(
      centerX - 48,
      350,
    );

    canvas.drawLine(
      leftHip,
      leftKnee,
      paint,
    );

    canvas.drawLine(
      leftKnee,
      leftFoot,
      paint,
    );

    /// Right Leg
    final rightHip =
    Offset(
      centerX + 4,
      208,
    );

    final rightKnee =
    Offset(
      centerX + 40,
      294,
    );

    final rightFoot =
    Offset(
      centerX + 47,
      350,
    );

    canvas.drawLine(
      rightHip,
      rightKnee,
      paint,
    );

    canvas.drawLine(
      rightKnee,
      rightFoot,
      paint,
    );

    /// Joint Points
    final points = [
      shoulder,
      hip,
      leftElbow,
      rightElbow,
      leftHand,
      rightHand,
      leftKnee,
      rightKnee,
      leftFoot,
      rightFoot,
    ];

    for (final point in points) {
      canvas.drawCircle(
        point,
        4,
        pointPaint,
      );
    }
  }

  @override
  bool shouldRepaint(
      covariant CustomPainter oldDelegate,
      ) {
    return false;
  }
}

/// ============================================================
/// Exercise Queue Item
/// ============================================================

class _ExerciseQueueItem
    extends StatelessWidget {
  final int number;

  final String title;
  final String subtitle;

  final bool isActive;
  final bool isDark;

  final bool isArabic;

  final Color cardColor;
  final Color borderColor;
  final Color primaryTextColor;
  final Color secondaryTextColor;

  final VoidCallback onTap;
  final VoidCallback? onWatchVideo;

  const _ExerciseQueueItem({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.isActive,
    required this.isDark,
    required this.isArabic,
    required this.cardColor,
    required this.borderColor,
    required this.primaryTextColor,
    required this.secondaryTextColor,
    required this.onTap,
    this.onWatchVideo,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,

      child: AnimatedContainer(
        duration:
        const Duration(
          milliseconds: 180,
        ),

        constraints:
        const BoxConstraints(
          minHeight: 72,
        ),

        padding:
        const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),

        decoration:
        BoxDecoration(
          color: isActive
              ? isDark
              ? const Color(
            0xFF16220F,
          )
              : const Color(
            0xFFF0F8EA,
          )
              : cardColor,

          borderRadius:
          BorderRadius.circular(18),

          border: Border.all(
            color: isActive
                ? neonGreen.withValues(
              alpha: 0.45,
            )
                : Colors.transparent,

            width: 1,
          ),
        ),

        child: Row(
          children: [
            /// Number
            Container(
              width: 39,
              height: 39,

              decoration:
              BoxDecoration(
                color: isActive
                    ? const Color(
                  0xFF214718,
                )
                    : isDark
                    ? const Color(
                  0xFF242524,
                )
                    : const Color(
                  0xFFE5EAE5,
                ),

                borderRadius:
                BorderRadius.circular(
                  11,
                ),
              ),

              child: Center(
                child: Text(
                  '$number',

                  style: TextStyle(
                    color: isActive
                        ? neonGreen
                        : secondaryTextColor,

                    fontSize: 13,

                    fontWeight:
                    FontWeight.w900,
                  ),
                ),
              ),
            ),

            const SizedBox(width: 14),

            /// Text
            Expanded(
              child: Column(
                mainAxisSize:
                MainAxisSize.min,

                mainAxisAlignment:
                MainAxisAlignment.center,

                crossAxisAlignment:
                CrossAxisAlignment.start,

                children: [
                  Text(
                    title,

                    textDirection: isArabic
                        ? TextDirection.rtl
                        : TextDirection.ltr,

                    maxLines: 2,

                    overflow:
                    TextOverflow.ellipsis,

                    style: TextStyle(
                      color: isActive
                          ? primaryTextColor
                          : secondaryTextColor,

                      fontSize: 14,

                      fontWeight:
                      FontWeight.w900,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    subtitle,

                    textDirection:
                    TextDirection.ltr,

                    maxLines: 2,

                    overflow:
                    TextOverflow.ellipsis,

                    style: TextStyle(
                      color:
                      secondaryTextColor,

                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),

            if (onWatchVideo != null) ...[
              IconButton(
                onPressed: onWatchVideo,
                tooltip: isArabic ? 'فيديو التمرين' : 'Watch Video',
                icon: const Icon(
                  Icons.ondemand_video_rounded,
                  color: Color(0xFFFF3B30),
                  size: 22,
                ),
              ),
              const SizedBox(width: 4),
            ],

            /// Active
            if (isActive)
              Container(
                padding:
                const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),

                decoration:
                BoxDecoration(
                  color: neonGreen,

                  borderRadius:
                  BorderRadius.circular(
                    10,
                  ),
                ),

                child: Text(
                  isArabic
                      ? 'نشط'
                      : 'Active',

                  style:
                  const TextStyle(
                    color: Colors.black,

                    fontSize: 10,

                    fontWeight:
                    FontWeight.w900,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// ============================================================
/// Workout Bottom Navigation
/// ============================================================

class _WorkoutBottomNavigation
    extends StatelessWidget {
  final bool isArabic;
  final bool isDark;

  final int selectedIndex;

  final Color secondaryTextColor;

  final VoidCallback onHomePressed;
  final VoidCallback onTrainPressed;
  final VoidCallback onNutritionPressed;
  final VoidCallback onStorePressed;
  final VoidCallback onProfilePressed;

  const _WorkoutBottomNavigation({
    required this.isArabic,
    required this.isDark,
    required this.selectedIndex,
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
            ? const Color(0xFF0B0C0B)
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
            MainAxisAlignment.spaceAround,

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
                              ? neonGreen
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
                              ? TextDirection
                              .rtl
                              : TextDirection
                              .ltr,

                          style:
                          TextStyle(
                            color: selected
                                ? neonGreen
                                : secondaryTextColor,

                            fontSize: 9,

                            fontWeight:
                            selected
                                ? FontWeight
                                .w800
                                : FontWeight
                                .w500,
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

                          width: selected
                              ? 4
                              : 0,

                          height: selected
                              ? 4
                              : 0,

                          decoration:
                          const BoxDecoration(
                            color:
                            neonGreen,

                            shape:
                            BoxShape
                                .circle,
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