import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/fitness_plan.dart';
import '../widgets/exercise_video_dialog.dart';
import 'dashboard_page.dart';
import 'post_workout_report_page.dart';
import 'live_workout_page.dart';
import '../theme/app_theme.dart';
import '../widgets/forma_bottom_nav.dart';

/// ============================================================
/// FORMA AI - Main Color
/// ============================================================

const Color neonGreen = FormaColors.primary;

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
/// FORMA AI - Workout Page
/// ============================================================

class WorkoutPage extends StatefulWidget {
  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;

  const WorkoutPage({super.key, this.onLocaleChanged, this.onThemeChanged});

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

  List<ExerciseItem> _exerciseItems = const <ExerciseItem>[];
  String _exerciseSource = 'built-in';
  String _trainingLocation = 'gym';
  Map<String, dynamic>? _lastResult;
  FitnessPlan? _plan;
  int _selectedWeekday = DateTime.now().weekday;
  bool _loading = true;
  bool _changingLocation = false;

  bool get _isHome => _trainingLocation == 'home';

  @override
  void initState() {
    super.initState();
    _exercises.first['active'] = true;
    _loadExercises();
    _loadLastResult();
  }

  /// Home: the 16 CV exercises from the backend catalogue (verified
  /// bundled fallback), each with its tutorial video and AI camera.
  /// Gym: the model plan placed on real weekdays — schedule table, videos,
  /// and deliberately no camera/Vision.
  Future<void> _loadExercises() async {
    final location = await ApiService.cachedTrainingLocation();
    var planMap = await ApiService.ensurePlan();
    final planLocation =
        planMap?['training_location']?.toString().toLowerCase() ??
        (planMap?['assessment'] is Map
            ? (planMap!['assessment'] as Map)['training_location']
                  ?.toString()
                  .toLowerCase()
            : null);
    if (planMap != null &&
        (planLocation == 'home' || planLocation == 'gym') &&
        planLocation != location) {
      planMap = await ApiService.ensurePlan(force: true) ?? planMap;
    }
    final plan = planMap == null ? null : FitnessPlan.fromMap(planMap);

    List<ExerciseItem> items;
    String source;
    if (location == 'home') {
      final result = await ApiService.fetchExercises();
      final backend = result.success && result.data != null
          ? FitnessPlan.parseExercises(result.data)
          : <ExerciseItem>[];
      items = FitnessPlan.mergeWithBundledCatalog(backend);
      source = backend.isEmpty
          ? 'bundled catalogue (offline)'
          : 'backend catalogue';
    } else {
      final session = plan == null
          ? null
          : FitnessPlan.sessionForWeekday(plan.days, _selectedWeekday);
      items = session?.exercises ?? const <ExerciseItem>[];
      source = plan == null
          ? 'no plan yet'
          : session == null
          ? 'rest day'
          : 'gym plan';
    }

    if (!mounted) return;
    setState(() {
      _trainingLocation = location;
      _plan = plan;
      _loading = false;
      _exerciseSource = source;
      _setExercises(items);
    });
  }

  void _setExercises(List<ExerciseItem> items) {
    _exerciseItems = items;
    _exercises = items.map((item) => item.toUiMap()).toList(growable: true);
    for (var i = 0; i < _exercises.length; i++) {
      _exercises[i]['active'] = i == 0;
    }
    _selectedExercise = 0;
    _isPlaying = false;
  }

  void _selectWeekday(int weekday) {
    setState(() {
      _selectedWeekday = weekday;
      final session = _plan == null
          ? null
          : FitnessPlan.sessionForWeekday(_plan!.days, weekday);
      _exerciseSource = session == null ? 'rest day' : 'gym plan';
      _setExercises(session?.exercises ?? const <ExerciseItem>[]);
    });
  }

  Future<void> _changeLocation(String location) async {
    if (_changingLocation || location == _trainingLocation) return;
    setState(() {
      _changingLocation = true;
      _loading = true;
    });
    await ApiService.saveTrainingLocation(location);
    await ApiService.ensurePlan(force: true);
    await _loadExercises();
    if (!mounted) return;
    setState(() => _changingLocation = false);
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
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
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
      showStartCameraButton:
          _isHome && (exercise['cvExercise']?.toString().isNotEmpty ?? false),
    );

    if (shouldStart == true && mounted) {
      _startLiveTrackingFor(exercise);
    }
  }

  Future<void> _openLiveTracking() => _openVideoDialogAndMaybeStart();

  void _startLiveTrackingFor(Map<String, dynamic> exercise) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    if (!_isHome) return; // Vision is Home-only.
    final exerciseKey = ExerciseItem.normaliseCvKey(
      exercise['cvExercise']?.toString(),
    );
    if (exerciseKey == null) return;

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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    /// ========================================================
    /// Colors
    /// ========================================================

    final backgroundColor = isDark
        ? const Color(0xFF070D18)
        : const Color(0xFFF4F7FA);

    final cardColor = isDark ? const Color(0xFF0E1728) : Colors.white;

    final secondaryTextColor = isDark
        ? Colors.white54
        : const Color(0xFF5B6B82);

    final borderColor = isDark
        ? const Color(0xFF142036)
        : const Color(0xFFDCE4EE);

    final currentExercise = _exercises.isEmpty
        ? null
        : _exercises[_selectedExercise];

    return Scaffold(
      backgroundColor: backgroundColor,

      /// ======================================================
      /// Bottom Navigation
      /// ======================================================
      bottomNavigationBar: FormaBottomNavBar(
        currentIndex: FormaBottomNavBar.trainIndex,
        onLocaleChanged: widget.onLocaleChanged,
        onThemeChanged: widget.onThemeChanged,
      ),
      floatingActionButton: AiCoachFab(
        onLocaleChanged: widget.onLocaleChanged,
        onThemeChanged: widget.onThemeChanged,
      ),

      /// ======================================================
      /// Body
      /// ======================================================
      body: FormaBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                  child: FormaPageHeader(
                    eyebrow: _isHome
                        ? (isArabic ? 'المنزل • رؤية AI' : 'Home • AI vision')
                        : (isArabic ? 'الجيم • جدول' : 'Gym • Schedule'),
                    title: isArabic ? 'التمرين' : 'Train',
                    subtitle: _isHome
                        ? (isArabic
                              ? 'الكاميرا بتتابع حركتك وتعدّ التكرارات.'
                              : 'The camera tracks your form and counts reps.')
                        : (isArabic
                              ? 'جدولك الأسبوعي وفيديو لكل تمرين.'
                              : 'Your weekly schedule, with a video per exercise.'),
                  ),
                ),

                /// ==================================================
                /// WORKOUT PREVIEW
                /// ==================================================
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 90),
                    child: Center(
                      child: CircularProgressIndicator(color: neonGreen),
                    ),
                  )
                else if (currentExercise != null)
                  _WorkoutPreview(
                    isArabic: isArabic,
                    isDark: isDark,
                    isHomeMode: _isHome,
                    exerciseName: isArabic
                        ? currentExercise['arabicName']
                        : currentExercise['name'],
                    videoUrl: _resolveExerciseVideoUrl(currentExercise),
                    isPlaying: _isPlaying,
                    onBackPressed: _openDashboard,
                    onPreviousPressed: _previousExercise,
                    onPlayPressed: _openLiveTracking,
                    onWatchVideoPressed: _openLiveTracking,
                    onNextPressed: _nextExercise,
                  )
                else
                  _EmptyTrainState(
                    isArabic: isArabic,
                    isHomeMode: _isHome,
                    hasPlan: _plan != null,
                    nextSessionLabel: _plan?.nextSession == null
                        ? null
                        : '${_plan!.nextSession!.weekdayFullLabel(isArabic)} • ${_plan!.nextSession!.name}',
                    onNextSession: _plan?.nextSession == null
                        ? null
                        : () => _selectWeekday(_plan!.nextSession!.weekday),
                  ),

                /// ==================================================
                /// EXERCISE QUEUE
                /// ==================================================
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 120),

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outline,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _ModeToggle(
                                selected: _isHome,
                                icon: Icons.videocam_rounded,
                                label: isArabic
                                    ? 'منزل • كاميرا AI'
                                    : 'Home • AI Camera',
                                onTap: _changingLocation
                                    ? null
                                    : () => _changeLocation('home'),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: _ModeToggle(
                                selected: !_isHome,
                                icon: Icons.calendar_month_rounded,
                                label: isArabic
                                    ? 'جيم • جدول أسبوعي'
                                    : 'Gym • Schedule',
                                onTap: _changingLocation
                                    ? null
                                    : () => _changeLocation('gym'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (!_isHome)
                        _WeeklyScheduleTable(
                          isArabic: isArabic,
                          isDark: isDark,
                          cardColor: cardColor,
                          borderColor: borderColor,
                          secondaryTextColor: secondaryTextColor,
                          days: _plan?.days ?? const [],
                          selectedWeekday: _selectedWeekday,
                          todayWeekday: DateTime.now().weekday,
                          onSelectWeekday: _selectWeekday,
                        )
                      else
                        Text(
                          isArabic
                              ? '١٦ تمرين بكاميرا AI وفيديو شرح لكل تمرين'
                              : '16 exercises with AI camera tracking and a tutorial video each',
                          style: TextStyle(
                            color: secondaryTextColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      if (!_isHome && _exerciseItems.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () {
                            final session = _plan == null
                                ? null
                                : FitnessPlan.sessionForWeekday(
                                    _plan!.days,
                                    _selectedWeekday,
                                  );
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PostWorkoutReportPage(
                                  mode: 'gym',
                                  gymDayName: session?.name ?? '',
                                  gymExercises: _exerciseItems,
                                  durationMinutes: session?.minutes ?? 0,
                                  onLocaleChanged: widget.onLocaleChanged,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.assignment_turned_in_outlined),
                          label: Text(
                            isArabic
                                ? 'خلصت الحصة — التقرير والتقييم'
                                : 'Finish session — report & feedback',
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: neonGreen,
                            foregroundColor: FormaColors.onPrimary,
                            minimumSize: const Size.fromHeight(52),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),

                      // ==================================================
                      // DATA SOURCE / LAST CV RESULT
                      // ==================================================
                      Text(
                        isArabic
                            ? 'المصدر: $_exerciseSource${_isHome && currentExercise != null ? ' • CV: ${currentExercise['cvExercise']}' : ''}'
                            : 'Source: $_exerciseSource${_isHome && currentExercise != null ? ' • CV: ${currentExercise['cvExercise']}' : ''}',

                        textDirection: isArabic
                            ? TextDirection.rtl
                            : TextDirection.ltr,

                        maxLines: 2,

                        overflow: TextOverflow.ellipsis,

                        style: TextStyle(
                          color: secondaryTextColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      if (_isHome && _lastResult != null) ...[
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

                      FormaSectionTitle(
                        title: _isHome
                            ? (isArabic
                                  ? 'تمارين الكاميرا (16)'
                                  : 'AI Camera Exercises (16)')
                            : (isArabic
                                  ? 'تمارين اليوم المختار'
                                  : 'Selected Day Exercises'),
                        subtitle: _isHome
                            ? (isArabic
                                  ? 'اختار تمرين وابدأ التتبع بالكاميرا.'
                                  : 'Pick an exercise to start camera tracking.')
                            : (isArabic
                                  ? 'شاهد الفيديو قبل ما تبدأ الحصة.'
                                  : 'Watch the video before your session.'),
                      ),

                      const SizedBox(height: 16),

                      /// ==================================================
                      /// Exercise Items
                      /// ==================================================
                      ...List.generate(_exercises.length, (index) {
                        final exercise = _exercises[index];

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),

                          child: _ExerciseQueueItem(
                            number: index + 1,

                            title: isArabic
                                ? exercise['arabicName']
                                : exercise['name'],

                            subtitle: _isHome
                                ? '${isArabic ? exercise['arabicSets'] : exercise['sets']} • ${exercise['cvExercise']}'
                                : '${isArabic ? exercise['arabicSets'] : exercise['sets']}',

                            isActive: index == _selectedExercise,

                            isDark: isDark,

                            cardColor: cardColor,

                            borderColor: borderColor,

                            primaryTextColor: isDark
                                ? Colors.white
                                : const Color(0xFF0C1A2E),

                            secondaryTextColor: secondaryTextColor,

                            isArabic: isArabic,

                            onTap: () {
                              _selectExercise(index);
                            },

                            onWatchVideo: () {
                              _openVideoDialogAndMaybeStart(index: index);
                            },
                          ),
                        );
                      }),
                    ],
                  ),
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
/// Workout Preview
/// ============================================================

class _WorkoutPreview extends StatelessWidget {
  final bool isArabic;
  final bool isDark;
  final bool isHomeMode;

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
    this.isHomeMode = false,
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
      height: 348,
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: FormaColors.darkBackground,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: FormaColors.darkBorder),
      ),
      child: Stack(
        children: [
          /// ======================================================
          /// Background Image (YouTube Thumbnail with Local Fallback)
          /// ======================================================

          Positioned.fill(
            child: Opacity(
              opacity: 0.55,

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
                    Color(0xCC070D18),
                    Color(0x33070D18),
                    Color(0xF2070D18),
                  ],

                  begin: Alignment.topCenter,

                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),

          /// ======================================================
          /// Fake AI Skeleton
          /// ======================================================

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

                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),

                  borderRadius: BorderRadius.circular(12),

                  border: Border.all(color: Colors.white12),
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
                    text: isHomeMode
                        ? (isArabic ? 'كاميرا AI • منزل' : 'AI CAMERA • HOME')
                        : (isArabic ? 'فيديو شرح • جيم' : 'VIDEO GUIDE • GYM'),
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
                        color: FormaColors.accent.withValues(alpha: 0.65),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.ondemand_video_rounded,
                          color: FormaColors.accent,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            isArabic ? 'فيديو التمرين' : 'Watch Demo Video',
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
                  mainAxisAlignment: MainAxisAlignment.center,

                  children: [
                    _ControlButton(
                      icon: Icons.skip_previous,

                      onTap: onPreviousPressed,
                    ),

                    const SizedBox(width: 12),

                    GestureDetector(
                      onTap: onPlayPressed,

                      child: Container(
                        width: 60,
                        height: 60,

                        decoration: const BoxDecoration(
                          gradient: FormaColors.primaryGradient,
                          shape: BoxShape.circle,
                        ),

                        child: Icon(
                          isHomeMode
                              ? Icons.videocam_rounded
                              : Icons.play_arrow_rounded,

                          color: FormaColors.onPrimary,

                          size: 30,
                        ),
                      ),
                    ),

                    const SizedBox(width: 12),

                    _ControlButton(icon: Icons.skip_next, onTap: onNextPressed),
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

      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),

      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.52),

        borderRadius: BorderRadius.circular(18),

        border: Border.all(color: Colors.white12),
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

  const _ControlButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,

      child: Container(
        width: 45,
        height: 45,

        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),

          borderRadius: BorderRadius.circular(13),

          border: Border.all(color: Colors.white12),
        ),

        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}

/// ============================================================
/// Pose Painter
/// ============================================================

class _ExerciseQueueItem extends StatelessWidget {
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
        duration: const Duration(milliseconds: 180),

        constraints: const BoxConstraints(minHeight: 72),

        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),

        decoration: BoxDecoration(
          color: isActive
              ? isDark
                    ? const Color(0xFF142036)
                    : const Color(0xFFEDF4E4)
              : cardColor,

          borderRadius: BorderRadius.circular(20),

          border: Border.all(
            color: isActive ? neonGreen : Theme.of(context).colorScheme.outline,
            width: isActive ? 1.5 : 1,
          ),
        ),

        child: Row(
          children: [
            /// Number
            Container(
              width: 39,
              height: 39,

              decoration: BoxDecoration(
                color: isActive
                    ? FormaColors.primary
                    : isDark
                    ? const Color(0xFF142036)
                    : const Color(0xFFEAEEF4),

                borderRadius: BorderRadius.circular(11),
              ),

              child: Center(
                child: Text(
                  '$number',

                  style: TextStyle(
                    color: isActive
                        ? FormaColors.onPrimary
                        : secondaryTextColor,

                    fontSize: 13,

                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),

            const SizedBox(width: 14),

            /// Text
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,

                mainAxisAlignment: MainAxisAlignment.center,

                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    title,

                    textDirection: isArabic
                        ? TextDirection.rtl
                        : TextDirection.ltr,

                    maxLines: 2,

                    overflow: TextOverflow.ellipsis,

                    style: TextStyle(
                      color: isActive ? primaryTextColor : secondaryTextColor,

                      fontSize: 14,

                      fontWeight: FontWeight.w900,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    subtitle,

                    textDirection: TextDirection.ltr,

                    maxLines: 2,

                    overflow: TextOverflow.ellipsis,

                    style: TextStyle(color: secondaryTextColor, fontSize: 10),
                  ),
                ],
              ),
            ),

            if (onWatchVideo != null) ...[
              IconButton(
                onPressed: onWatchVideo,
                tooltip: isArabic ? 'فيديو التمرين' : 'Watch Video',
                icon: Icon(
                  Icons.ondemand_video_rounded,
                  color: isDark ? FormaColors.accent : FormaColors.accentDark,
                  size: 22,
                ),
              ),
              const SizedBox(width: 4),
            ],

            /// Active
            if (isActive)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),

                decoration: BoxDecoration(
                  color: neonGreen,

                  borderRadius: BorderRadius.circular(10),
                ),

                child: Text(
                  isArabic ? 'نشط' : 'Active',

                  style: const TextStyle(
                    color: FormaColors.onPrimary,

                    fontSize: 10,

                    fontWeight: FontWeight.w900,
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

/// Weekly Gym schedule: Saturday-first table, today highlighted, rest days
/// explicit, tap a day to see its session. No Vision anywhere here.
class _WeeklyScheduleTable extends StatelessWidget {
  final bool isArabic;
  final bool isDark;
  final Color cardColor;
  final Color borderColor;
  final Color secondaryTextColor;
  final List<WorkoutDay> days;
  final int selectedWeekday;
  final int todayWeekday;
  final ValueChanged<int> onSelectWeekday;

  const _WeeklyScheduleTable({
    required this.isArabic,
    required this.isDark,
    required this.cardColor,
    required this.borderColor,
    required this.secondaryTextColor,
    required this.days,
    required this.selectedWeekday,
    required this.todayWeekday,
    required this.onSelectWeekday,
  });

  @override
  Widget build(BuildContext context) {
    const weekOrder = [6, 7, 1, 2, 3, 4, 5];
    final primaryText = isDark ? Colors.white : const Color(0xFF0C1A2E);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isArabic ? 'الجدول الأسبوعي' : 'Weekly Schedule',
            style: TextStyle(
              color: primaryText,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isArabic
                ? 'اضغط أي يوم عشان تشوف تمرينه وفيديوهاته.'
                : 'Tap any day to see its session and videos.',
            style: TextStyle(color: secondaryTextColor, fontSize: 12),
          ),
          const SizedBox(height: 14),
          for (final weekday in weekOrder) ...[
            Builder(
              builder: (context) {
                final session = FitnessPlan.sessionForWeekday(days, weekday);
                final selected = weekday == selectedWeekday;
                final isToday = weekday == todayWeekday;
                final labelDay = WorkoutDay(
                  name: session?.name ?? '',
                  weekday: weekday,
                  exercises: session?.exercises ?? const [],
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    onTap: () => onSelectWeekday(weekday),
                    borderRadius: BorderRadius.circular(16),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? neonGreen.withValues(alpha: 0.14)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected ? neonGreen : borderColor,
                          width: selected ? 1.4 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 86,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  labelDay.weekdayLabel(isArabic),
                                  style: TextStyle(
                                    color: selected
                                        ? (isDark
                                              ? neonGreen
                                              : FormaColors.primaryDark)
                                        : primaryText,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                if (isToday)
                                  Text(
                                    isArabic ? 'النهارده' : 'Today',
                                    style: const TextStyle(
                                      color: neonGreen,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Text(
                              session == null
                                  ? (isArabic ? 'راحة' : 'Rest')
                                  : session.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: session == null
                                    ? secondaryTextColor
                                    : primaryText,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            session == null
                                ? '—'
                                : isArabic
                                ? '${session.exercises.length} تمارين'
                                : '${session.exercises.length} exercises',
                            style: TextStyle(
                              color: secondaryTextColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyTrainState extends StatelessWidget {
  final bool isArabic;
  final bool isHomeMode;
  final bool hasPlan;
  final String? nextSessionLabel;
  final VoidCallback? onNextSession;

  const _EmptyTrainState({
    required this.isArabic,
    required this.isHomeMode,
    required this.hasPlan,
    this.nextSessionLabel,
    this.onNextSession,
  });

  @override
  Widget build(BuildContext context) {
    final title = !hasPlan
        ? (isArabic ? 'لسه مفيش خطة' : 'No plan yet')
        : (isArabic ? 'يوم راحة' : 'Rest day');
    final body = !hasPlan
        ? (isArabic
              ? 'كمّل بياناتك وولّد الخطة عشان الجدول يظهر هنا.'
              : 'Complete your profile and generate a plan to see the schedule here.')
        : (isArabic
              ? 'مفيش تمرين في اليوم ده. الراحة جزء من الخطة.'
              : 'No session this day. Rest is part of the plan.');
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: FormaColors.heroGradient,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            hasPlan ? Icons.bedtime_rounded : Icons.fitness_center,
            color: neonGreen,
            size: 34,
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: const TextStyle(color: Colors.white70, height: 1.45),
          ),
          if (nextSessionLabel != null && onNextSession != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onNextSession,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(
                isArabic
                    ? 'التمرين الجاي: $nextSessionLabel'
                    : 'Next: $nextSessionLabel',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: neonGreen,
                foregroundColor: FormaColors.onPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One half of the Home/Gym pill toggle on Train.
class _ModeToggle extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _ModeToggle({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 48,
          decoration: BoxDecoration(
            gradient: selected ? FormaColors.primaryGradient : null,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected
                    ? FormaColors.onPrimary
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected
                        ? FormaColors.onPrimary
                        : theme.colorScheme.onSurfaceVariant,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
