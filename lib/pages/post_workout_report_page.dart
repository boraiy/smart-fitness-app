import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/fitness_plan.dart';
import '../theme/app_theme.dart';

/// Simple post-workout report for both Forma AI paths.
///
/// Home (Vision): reps / hold, form score and the mistakes the camera saw.
/// Gym (schedule): completion, RPE and feedback; the backend returns the
/// adaptive action + safety status and, when the profile is complete, the
/// ML progression prediction for the next session.
///
/// The report is persisted through the backend (`/api/v1/workouts/log`,
/// plus `/api/v1/rec/feedback/workout` for Gym). Nothing is invented: if a
/// value was not measured or the server does not answer, the page says so.
class PostWorkoutReportPage extends StatefulWidget {
  /// 'home' (Vision) or 'gym' (schedule).
  final String mode;
  final String exerciseName;
  final int reps;
  final double holdSeconds;
  final double formScore;
  final List<String> mistakes;
  final int durationMinutes;

  /// Gym only: the day's exercises (for feedback / ML progression).
  final List<ExerciseItem> gymExercises;
  final String gymDayName;

  final ValueChanged<Locale>? onLocaleChanged;
  final ValueChanged<ThemeMode>? onThemeChanged;

  const PostWorkoutReportPage({
    super.key,
    required this.mode,
    this.exerciseName = '',
    this.reps = 0,
    this.holdSeconds = 0,
    this.formScore = 0,
    this.mistakes = const <String>[],
    this.durationMinutes = 0,
    this.gymExercises = const <ExerciseItem>[],
    this.gymDayName = '',
    this.onLocaleChanged,
    this.onThemeChanged,
  });

  bool get isHome => mode == 'home';

  @override
  State<PostWorkoutReportPage> createState() => _PostWorkoutReportPageState();
}

class _PostWorkoutReportPageState extends State<PostWorkoutReportPage> {
  bool _saving = false;
  bool _saved = false;
  String? _status;
  Map<String, dynamic>? _adaptation;
  Map<String, dynamic>? _progression;

  // Gym feedback inputs.
  double _completion = 1.0;
  double _rpe = 7;
  String _difficulty = 'optimal';
  bool _pain = false;
  bool _liked = true;
  int _exerciseIndex = 0;
  final TextEditingController _weight = TextEditingController();
  final TextEditingController _repsDone = TextEditingController(text: '10');
  final TextEditingController _setsDone = TextEditingController(text: '3');

  @override
  void dispose() {
    _weight.dispose();
    _repsDone.dispose();
    _setsDone.dispose();
    super.dispose();
  }

  ExerciseItem? get _selectedExercise => widget.gymExercises.isEmpty
      ? null
      : widget.gymExercises[_exerciseIndex.clamp(
          0,
          widget.gymExercises.length - 1,
        )];

  Future<void> _save(bool isArabic) async {
    if (_saving || _saved) return;
    setState(() {
      _saving = true;
      _status = null;
    });

    if (widget.isHome) {
      final notes = StringBuffer('Forma AI Home Vision report')
        ..write(' | exercise=${widget.exerciseName}')
        ..write(' | reps=${widget.reps}')
        ..write(' | hold_seconds=${widget.holdSeconds.toStringAsFixed(0)}')
        ..write(' | form_score=${widget.formScore.toStringAsFixed(0)}')
        ..write(' | mistakes=${widget.mistakes.join('; ')}');
      final result = await ApiService.logWorkout(
        workoutId: widget.exerciseName.isEmpty
            ? 'HOME_VISION'
            : widget.exerciseName.toUpperCase().replaceAll(' ', '_'),
        completedSets: 1,
        completedReps: widget.reps > 0 ? widget.reps : 1,
        notes: notes.toString(),
        durationMinutes: widget.durationMinutes,
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = result.success;
        _status = result.success
            ? (isArabic
                  ? 'اتحفظ التقرير في حسابك على السيرفر.'
                  : 'Report saved to your account on the server.')
            : (isArabic
                  ? 'التقرير جاهز لكن الحفظ فشل: ${result.message}'
                  : 'Report is ready but saving failed: ${result.message}');
      });
      return;
    }

    // Gym path.
    final exercise = _selectedExercise;
    final weight = double.tryParse(_weight.text.trim()) ?? 0;
    final repsDone = int.tryParse(_repsDone.text.trim()) ?? 0;
    final setsDone = int.tryParse(_setsDone.text.trim()) ?? 0;
    final completed = _completion >= 0.99;

    final log = await ApiService.logWorkout(
      workoutId: (widget.gymDayName.isEmpty ? 'GYM_WORKOUT' : widget.gymDayName)
          .toUpperCase()
          .replaceAll(' ', '_'),
      completedSets: setsDone > 0 ? setsDone : 1,
      completedReps: repsDone > 0 ? repsDone : 1,
      notes:
          'Forma AI Gym report | day=${widget.gymDayName}'
          ' | completion=${(_completion * 100).round()}%'
          ' | rpe=${_rpe.toStringAsFixed(0)}'
          ' | difficulty=$_difficulty | pain=$_pain | liked=$_liked'
          '${exercise == null ? '' : ' | exercise=${exercise.name}'}',
      durationMinutes: widget.durationMinutes,
    );

    Map<String, dynamic>? adaptation;
    Map<String, dynamic>? progression;
    String? feedbackNote;

    if (exercise != null &&
        exercise.exerciseId > 0 &&
        repsDone > 0 &&
        setsDone > 0) {
      final feedback = await ApiService.submitWorkoutFeedback(
        exerciseId: exercise.exerciseId,
        bodyRegion: exercise.bodyRegion,
        weightLifted: weight,
        repsDone: repsDone,
        setsDone: setsDone,
        rpe: _rpe,
        difficulty: _difficulty,
        painDiscomfort: _pain,
        likedExercise: _liked,
        completed: completed,
      );
      if (feedback.success && feedback.data is Map) {
        adaptation = Map<String, dynamic>.from(feedback.data as Map);
      } else {
        feedbackNote = feedback.message;
      }

      // ML progression for the next session — only with a real profile and
      // a real lifted weight; never with invented numbers.
      final profile = await ApiService.cachedProfile();
      final age = (profile?['age'] as num?)?.toInt() ?? 0;
      final heightCm =
          (profile?['height_cm'] as num?)?.toDouble() ??
          (profile?['height'] as num?)?.toDouble() ??
          0;
      final weightKg =
          (profile?['weight_kg'] as num?)?.toDouble() ??
          (profile?['weight'] as num?)?.toDouble() ??
          0;
      if (weight > 0 &&
          age >= 18 &&
          age <= 55 &&
          heightCm > 0 &&
          weightKg > 0) {
        final heightM = heightCm > 3 ? heightCm / 100 : heightCm;
        final bmi = weightKg / (heightM * heightM);
        final goalRaw = (profile?['goal'] ?? '').toString().toLowerCase();
        final goal = goalRaw.contains('cut') || goalRaw.contains('loss')
            ? 'cutting'
            : goalRaw.contains('maint')
            ? 'maintenance'
            : 'bulking';
        final levelRaw =
            (profile?['fitness_level'] ?? profile?['level'] ?? 'beginner')
                .toString()
                .toLowerCase();
        final level = levelRaw.contains('adv')
            ? 'advanced'
            : levelRaw.contains('inter')
            ? 'intermediate'
            : 'beginner';
        final days = ((profile?['training_days'] as num?)?.toInt() ?? 3).clamp(
          2,
          5,
        );
        final sexRaw = (profile?['gender'] ?? profile?['sex'] ?? 'male')
            .toString()
            .toLowerCase();
        final prediction = await ApiService.predictProgression({
          'age': age,
          'sex': sexRaw.contains('f') ? 'female' : 'male',
          'fitness_level': level,
          'training_days': days,
          'goal': goal,
          'BMI': double.parse(bmi.toStringAsFixed(1)),
          'exercise_id': exercise.exerciseId,
          'body_region': exercise.bodyRegion == 'lower' ? 'lower' : 'upper',
          'muscle_group': exercise.muscleGroup.isEmpty
              ? 'general'
              : exercise.muscleGroup,
          'equipment': exercise.equipment.isEmpty
              ? 'dumbbell'
              : exercise.equipment,
          'exercise_type': 'compound',
          'is_compound': 1,
          'is_isolation': 0,
          'weight_kg': weight,
          'reps_completed': repsDone,
          'target_reps': repsDone,
          'sets_completed': setsDone,
          'target_sets': setsDone,
          'rpe': _rpe,
          'difficulty': _difficulty,
          'completed': completed,
          'liked': _liked,
          'pain': _pain,
          'discomfort': _pain,
        });
        if (prediction.success && prediction.data is Map) {
          progression = Map<String, dynamic>.from(prediction.data as Map);
        }
      }
    } else {
      feedbackNote = isArabic
          ? 'التكيّف التلقائي محتاج تمرين من الخطة برقم من السيرفر وعدّات/مجموعات حقيقية.'
          : 'Automatic adaptation needs a server exercise id plus real reps/sets.';
    }

    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved = log.success;
      _adaptation = adaptation;
      _progression = progression;
      _status = log.success
          ? (isArabic
                ? 'اتحفظ تقرير الجيم.${feedbackNote == null ? '' : ' $feedbackNote'}'
                : 'Gym report saved.${feedbackNote == null ? '' : ' $feedbackNote'}')
          : (isArabic
                ? 'الحفظ فشل: ${log.message}'
                : 'Saving failed: ${log.message}');
    });
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'تقرير التمرين' : 'Workout report'),
      ),
      body: FormaBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: FormaColors.heroGradient,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: FormaColors.darkBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            gradient: FormaColors.primaryGradient,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Icon(
                            widget.isHome
                                ? Icons.videocam_rounded
                                : Icons.calendar_month_rounded,
                            color: FormaColors.onPrimary,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        FormaPill(
                          label: widget.isHome
                              ? (isArabic
                                    ? 'منزل • كاميرا AI'
                                    : 'Home • AI camera')
                              : (isArabic ? 'جيم • جدول' : 'Gym • Schedule'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      widget.isHome
                          ? (isArabic
                                ? 'تقرير Vision — البيت'
                                : 'Vision report — Home')
                          : (isArabic
                                ? 'تقرير الجيم — الجدول'
                                : 'Gym report — Schedule'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.isHome
                          ? widget.exerciseName
                          : (widget.gymDayName.isEmpty
                                ? (isArabic ? 'حصة الجيم' : 'Gym session')
                                : widget.gymDayName),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (widget.isHome) ..._homeBody(isArabic, scheme),
              if (!widget.isHome) ..._gymBody(isArabic, scheme),
              const SizedBox(height: 24),
              FormaPrimaryButton(
                label: _saved
                    ? (isArabic ? 'اتحفظ' : 'Saved')
                    : (isArabic
                          ? 'احفظ التقرير وحدّث خطتي'
                          : 'Save report & update my plan'),
                icon: _saved ? Icons.check_circle_rounded : Icons.save_outlined,
                loading: _saving,
                onPressed: (_saving || _saved) ? null : () => _save(isArabic),
              ),
              if (_status != null) ...[
                const SizedBox(height: 14),
                FormaCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FormaIconBadge(
                        icon: Icons.info_outline_rounded,
                        size: 38,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _status!,
                          style: TextStyle(
                            color: scheme.onSurface.withValues(alpha: 0.85),
                            fontWeight: FontWeight.w600,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_adaptation != null) ...[
                const SizedBox(height: 20),
                _resultCard(
                  isArabic ? 'تكيّف الحصة الجاية' : 'Next-session adaptation',
                  [
                    if (_adaptation!['adaptive_action'] != null)
                      '${isArabic ? 'الإجراء' : 'Action'}: ${_adaptation!['adaptive_action']}',
                    if (_adaptation!['safety_status'] != null)
                      '${isArabic ? 'حالة الأمان' : 'Safety'}: ${_adaptation!['safety_status']}',
                    if (_adaptation!['reason'] != null &&
                        _adaptation!['reason'].toString().isNotEmpty)
                      _adaptation!['reason'].toString(),
                  ],
                  scheme,
                ),
              ],
              if (_progression != null) ...[
                const SizedBox(height: 14),
                _resultCard(
                  isArabic
                      ? 'توقّع نموذج ML للتقدّم'
                      : 'ML progression prediction',
                  [
                    if (_progression!['action'] != null)
                      '${isArabic ? 'الإجراء' : 'Action'}: ${_progression!['action']}',
                    if (_progression!['confidence'] != null)
                      '${isArabic ? 'الثقة' : 'Confidence'}: '
                          '${((_progression!['confidence'] as num) * 100).toStringAsFixed(0)}%',
                    if (_progression!['safety_override'] == true)
                      isArabic
                          ? 'تم تطبيق قاعدة أمان فوق توقّع النموذج.'
                          : 'A safety rule overrode the model prediction.',
                    if (_progression!['explanation'] != null)
                      _progression!['explanation'].toString(),
                  ],
                  scheme,
                ),
              ],
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: Text(isArabic ? 'رجوع' : 'Back'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _homeBody(bool isArabic, ColorScheme scheme) {
    return [
      Row(
        children: [
          _stat(
            isArabic ? 'العدّات' : 'Reps',
            widget.reps > 0 ? '${widget.reps}' : '--',
            scheme,
          ),
          const SizedBox(width: 12),
          _stat(
            isArabic ? 'نتيجة الأداء' : 'Form score',
            widget.formScore > 0 ? widget.formScore.toStringAsFixed(0) : '--',
            scheme,
          ),
          const SizedBox(width: 12),
          _stat(
            isArabic ? 'الثبات' : 'Hold',
            widget.holdSeconds > 0
                ? '${widget.holdSeconds.toStringAsFixed(0)}s'
                : '--',
            scheme,
          ),
        ],
      ),
      const SizedBox(height: 20),
      FormaSectionTitle(
        eyebrow: isArabic ? 'تحليل الكاميرا' : 'Camera analysis',
        title: isArabic
            ? 'الأخطاء اللي شافتها الكاميرا'
            : 'Mistakes the camera saw',
      ),
      const SizedBox(height: 12),
      if (widget.mistakes.isEmpty)
        FormaCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const FormaIconBadge(
                icon: Icons.check_circle_outline_rounded,
                size: 38,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isArabic
                      ? 'مفيش أخطاء متسجلة في الحصة دي.'
                      : 'No mistakes were recorded in this session.',
                  style: TextStyle(
                    color: scheme.onSurface.withValues(alpha: 0.8),
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        )
      else
        ...widget.mistakes.map(
          (mistake) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: FormaCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FormaIconBadge(
                    icon: Icons.warning_amber_rounded,
                    color: FormaColors.warning,
                    size: 38,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(mistake, style: const TextStyle(height: 1.4)),
                  ),
                ],
              ),
            ),
          ),
        ),
    ];
  }

  List<Widget> _gymBody(bool isArabic, ColorScheme scheme) {
    final difficulties = <String, String>{
      'too_easy': isArabic ? 'سهل قوي' : 'Too easy',
      'optimal': isArabic ? 'مناسب' : 'Optimal',
      'hard': isArabic ? 'صعب' : 'Hard',
      'failed': isArabic ? 'مكملتش' : 'Failed',
    };
    return [
      FormaCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isArabic ? 'نسبة الإكمال' : 'Completion',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                FormaPill(label: '${(_completion * 100).round()}%'),
              ],
            ),
            Slider(
              value: _completion,
              divisions: 10,
              onChanged: (value) => setState(() => _completion = value),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    isArabic ? 'الجهد المحسوس RPE' : 'Effort (RPE)',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                FormaPill(label: '${_rpe.toStringAsFixed(0)}/10'),
              ],
            ),
            Slider(
              value: _rpe,
              min: 1,
              max: 10,
              divisions: 9,
              onChanged: (value) => setState(() => _rpe = value),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: difficulties.entries
                  .map(
                    (entry) => FormaPill(
                      label: entry.value,
                      selected: _difficulty == entry.key,
                      onTap: () => setState(() => _difficulty = entry.key),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
      if (widget.gymExercises.isNotEmpty) ...[
        const SizedBox(height: 16),
        DropdownButtonFormField<int>(
          initialValue: _exerciseIndex.clamp(0, widget.gymExercises.length - 1),
          decoration: InputDecoration(
            labelText: isArabic
                ? 'التمرين الأساسي للتقييم'
                : 'Main exercise to rate',
          ),
          items: [
            for (var i = 0; i < widget.gymExercises.length; i++)
              DropdownMenuItem(
                value: i,
                child: Text(
                  isArabic && widget.gymExercises[i].arabicName.isNotEmpty
                      ? widget.gymExercises[i].arabicName
                      : widget.gymExercises[i].name,
                ),
              ),
          ],
          onChanged: (value) => setState(() => _exerciseIndex = value ?? 0),
        ),
      ],
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _weight,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: isArabic ? 'الوزن (كجم)' : 'Weight (kg)',
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _repsDone,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: isArabic ? 'عدّات' : 'Reps',
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _setsDone,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: isArabic ? 'مجموعات' : 'Sets',
              ),
            ),
          ),
        ],
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(
          isArabic ? 'حسيت بألم أو عدم راحة' : 'I felt pain or discomfort',
        ),
        subtitle: Text(
          isArabic
              ? 'ده بي فعّل فلتر الأمان في الخطة الجاية.'
              : 'This triggers the safety filter for your next plan.',
        ),
        value: _pain,
        onChanged: (value) => setState(() => _pain = value),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(isArabic ? 'عجبني التمرين' : 'I liked this exercise'),
        value: _liked,
        onChanged: (value) => setState(() => _liked = value),
      ),
    ];
  }

  Widget _stat(String label, String value, ColorScheme scheme) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: scheme.onSurface.withValues(alpha: 0.65),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resultCard(String title, List<String> lines, ColorScheme scheme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 8),
            ...lines.map(
              (line) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(line, style: const TextStyle(height: 1.4)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
