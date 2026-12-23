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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final muted = theme.colorScheme.onSurfaceVariant;
    final selectedColor = isDark
        ? FormaColors.primary
        : FormaColors.primaryDark;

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

    // Floating pill bar: navy surface, hairline border, one raised
    // gradient coach button in the centre. Selected tab = lime icon +
    // label with a soft pill behind it; everything else stays quiet.
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: isDark
              ? FormaColors.darkSurface.withValues(alpha: 0.97)
              : Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: theme.colorScheme.outline),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.10),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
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
                  borderRadius: BorderRadius.circular(18),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: isCoach ? 54 : 46,
                          height: isCoach ? 54 : 34,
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
                              isCoach ? 19 : 12,
                            ),
                          ),
                          child: Icon(
                            selected ? item.$2 : item.$1,
                            color: isCoach
                                ? FormaColors.onPrimary
                                : selected
                                ? selectedColor
                                : muted,
                            size: isCoach ? 28 : 22,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isArabic ? item.$4 : item.$3,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected || isCoach ? selectedColor : muted,
                            fontSize: 9.5,
                            fontWeight: selected || isCoach
                                ? FontWeight.w800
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
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: FormaColors.primaryGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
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
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.smart_toy_rounded,
                  color: FormaColors.onPrimary,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Text(
                  isArabic ? 'المدرب الذكي' : 'AI Coach',
                  style: const TextStyle(
                    color: FormaColors.onPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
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
