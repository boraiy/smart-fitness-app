import 'package:flutter/material.dart';

import '../pages/dashboard_page.dart';
import '../pages/workout_page.dart';
import '../pages/nutrition_page.dart';
import '../pages/store_page.dart';

const Color neonGreen = Color(0xFF72FF00);

class FitProBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;

  const FitProBottomNavBar({
    super.key,
    required this.currentIndex,
    this.onLocaleChanged,
    this.onThemeChanged,
  });

  void _onItemTapped(BuildContext context, int index) {
    if (index == currentIndex) return;

    Widget targetPage;
    switch (index) {
      case 0:
        targetPage = DashboardPage(
          onLocaleChanged: onLocaleChanged,
          onThemeChanged: onThemeChanged,
        );
        break;
      case 1:
        targetPage = WorkoutPage(
          onLocaleChanged: onLocaleChanged,
          onThemeChanged: onThemeChanged,
        );
        break;
      case 2:
        targetPage = NutritionPage(
          onLocaleChanged: onLocaleChanged,
          onThemeChanged: onThemeChanged,
        );
        break;
      case 3:
        targetPage = StorePage(
          onLocaleChanged: onLocaleChanged,
          onThemeChanged: onThemeChanged,
        );
        break;
      case 4:
      default:
        targetPage = DashboardPage(
          onLocaleChanged: onLocaleChanged,
          onThemeChanged: onThemeChanged,
        );
        break;
    }

    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => targetPage,
        transitionsBuilder: (context, animation, secondaryAnimation, child) => child,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    final secondaryTextColor = isDark ? Colors.white54 : const Color(0xFF68756C);

    final items = [
      (Icons.home_outlined, Icons.home, 'Home', 'الرئيسية'),
      (Icons.fitness_center_outlined, Icons.fitness_center, 'Train', 'التمرين'),
      (Icons.restaurant_outlined, Icons.restaurant, 'Nutrition', 'التغذية'),
      (Icons.shopping_bag_outlined, Icons.shopping_bag, 'Store', 'المتجر'),
      (Icons.person_outline, Icons.person, 'Profile', 'الحساب'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0B0C0B) : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? const Color(0xFF222322) : const Color(0xFFDCE4DD),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(items.length, (index) {
              final selected = currentIndex == index;
              final item = items[index];

              return Expanded(
                child: InkWell(
                  onTap: () => _onItemTapped(context, index),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          selected ? item.$2 : item.$1,
                          color: selected ? neonGreen : secondaryTextColor,
                          size: 22,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          isArabic ? item.$4 : item.$3,
                          textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
                          style: TextStyle(
                            color: selected ? neonGreen : secondaryTextColor,
                            fontSize: 9,
                            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                          ),
                        ),
                      ],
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
