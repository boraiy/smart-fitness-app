import 'package:flutter/material.dart';

import '../pages/ai_coach_page.dart';
import '../pages/dashboard_page.dart';
import '../pages/nutrition_page.dart';
import '../pages/profile_page.dart';
import '../pages/workout_page.dart';
import '../theme/app_theme.dart';

/// Shared bottom navigation for every main surface:
/// Home · Train · AI Coach (raised, centre) · Nutrition · Profile.
///
/// There is no Store tab anywhere in the app.
class FormaBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;

  /// Lets the dashboard keep its profile sheet if it wants to; by default
  /// the Profile tab opens the real profile page.
  final VoidCallback? onProfilePressed;

  const FormaBottomNavBar({
    super.key,
    required this.currentIndex,
    this.onLocaleChanged,
    this.onThemeChanged,
    this.onProfilePressed,
  });

  static const int homeIndex = 0;
  static const int trainIndex = 1;
  static const int coachIndex = 2;
  static const int nutritionIndex = 3;
  static const int profileIndex = 4;

  void _open(BuildContext context, int index) {
    if (index == currentIndex && index != coachIndex) return;
    if (index == profileIndex && onProfilePressed != null) {
      onProfilePressed!();
      return;
    }
    final Widget page = switch (index) {
      homeIndex => DashboardPage(
        onLocaleChanged: onLocaleChanged,
        onThemeChanged: onThemeChanged,
      ),
      trainIndex => WorkoutPage(
        onLocaleChanged: onLocaleChanged,
        onThemeChanged: onThemeChanged,
      ),
      coachIndex => AICoachPage(
        onLocaleChanged: onLocaleChanged,
        onThemeChanged: onThemeChanged,
      ),
      nutritionIndex => NutritionPage(
        onLocaleChanged: onLocaleChanged,
        onThemeChanged: onThemeChanged,
      ),
      _ => ProfilePage(
        onLocaleChanged: onLocaleChanged,
        onThemeChanged: onThemeChanged,
      ),
    };
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => page,
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 160),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final muted = isDark ? Colors.white54 : const Color(0xFF68756C);

    final items = <(IconData, IconData, String, String)>[
      (Icons.home_outlined, Icons.home_rounded, 'Home', 'الرئيسية'),
      (Icons.fitness_center_outlined, Icons.fitness_center, 'Train', 'التمرين'),
      (Icons.smart_toy_outlined, Icons.smart_toy_rounded, 'AI Coach', 'المدرب'),
      (
        Icons.restaurant_outlined,
        Icons.restaurant_rounded,
        'Nutrition',
        'التغذية',
      ),
      (Icons.person_outline_rounded, Icons.person_rounded, 'Profile', 'الحساب'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0A120E) : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? FormaColors.darkBorder : FormaColors.lightBorder,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
            blurRadius: 18,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(items.length, (index) {
              final selected = currentIndex == index;
              final item = items[index];
              final isCoach = index == coachIndex;
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: selected,
                  label: isArabic ? item.$4 : item.$3,
                  child: InkWell(
                    onTap: () => _open(context, index),
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: isCoach ? 52 : 42,
                            height: isCoach ? 52 : 34,
                            decoration: BoxDecoration(
                              gradient: isCoach
                                  ? FormaColors.primaryGradient
                                  : null,
                              color: isCoach
                                  ? null
                                  : selected
                                  ? FormaColors.primary.withValues(alpha: 0.16)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(
                                isCoach ? 18 : 12,
                              ),
                              boxShadow: isCoach
                                  ? [
                                      BoxShadow(
                                        color: FormaColors.primary.withValues(
                                          alpha: 0.35,
                                        ),
                                        blurRadius: 14,
                                        offset: const Offset(0, 5),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Icon(
                              selected ? item.$2 : item.$1,
                              color: isCoach
                                  ? Colors.black
                                  : selected
                                  ? FormaColors.primary
                                  : muted,
                              size: isCoach ? 27 : 22,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isArabic ? item.$4 : item.$3,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: selected || isCoach
                                  ? FormaColors.primary
                                  : muted,
                              fontSize: 9.5,
                              fontWeight: selected || isCoach
                                  ? FontWeight.w900
                                  : FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// Prominent AI Coach floating button for the main surfaces.
class AiCoachFab extends StatelessWidget {
  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;

  const AiCoachFab({super.key, this.onLocaleChanged, this.onThemeChanged});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return FloatingActionButton.extended(
      heroTag: 'ai-coach-fab',
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AICoachPage(
              onLocaleChanged: onLocaleChanged,
              onThemeChanged: onThemeChanged,
            ),
          ),
        );
      },
      icon: const Icon(Icons.smart_toy_rounded),
      label: Text(
        isArabic ? 'المدرب الذكي' : 'AI Coach',
        style: const TextStyle(fontWeight: FontWeight.w900),
      ),
    );
  }
}
