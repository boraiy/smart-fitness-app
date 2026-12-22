import 'package:flutter/material.dart';

/// Single visual identity for Forma AI — graduation project 2025-2026,
/// supervised by Dr. Nehal Tarek Hassan. Palette follows the project deck:
/// deep navy, Forma blue and teal, with the app's neon accent.
///
/// Pages historically hard-coded their own greens/backgrounds. New and
/// refactored surfaces read from here, and the legacy neon value is kept in
/// sync with [FormaColors.primary] so the whole app reads as one product.
abstract final class FormaColors {
  static const Color primary = Color(0xFF86FF3C);
  static const Color primaryDark = Color(0xFF2E7D32);
  static const Color accent = Color(0xFF38E1C6);
  static const Color warning = Color(0xFFFFA21A);
  static const Color danger = Color(0xFFFF684D);

  static const Color darkBackground = Color(0xFF060B09);
  static const Color darkSurface = Color(0xFF101915);
  static const Color darkSurfaceMuted = Color(0xFF16211B);
  static const Color darkBorder = Color(0xFF24362B);

  static const Color lightBackground = Color(0xFFF3F7F3);
  static const Color lightSurface = Colors.white;
  static const Color lightSurfaceMuted = Color(0xFFEBF3EC);
  static const Color lightBorder = Color(0xFFD7E5DA);

  static const Color formaBlue = Color(0xFF4B68FF);
  static const Color formaTeal = Color(0xFF0D7C7B);
  static const Color formaNavy = Color(0xFF06142E);

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [formaNavy, Color(0xFF0F303F), formaTeal],
  );

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, accent],
  );
}

abstract final class FormaTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: FormaColors.primary,
          brightness: brightness,
        ).copyWith(
          primary: isDark ? FormaColors.primary : FormaColors.primaryDark,
          onPrimary: isDark ? Colors.black : Colors.white,
          secondary: FormaColors.accent,
          surface: isDark ? FormaColors.darkSurface : FormaColors.lightSurface,
          onSurface: isDark ? Colors.white : const Color(0xFF101613),
          outline: isDark ? FormaColors.darkBorder : FormaColors.lightBorder,
        );
    final border = isDark ? FormaColors.darkBorder : FormaColors.lightBorder;
    final muted = isDark
        ? FormaColors.darkSurfaceMuted
        : FormaColors.lightSurfaceMuted;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: isDark
          ? FormaColors.darkBackground
          : FormaColors.lightBackground,
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: muted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: FormaColors.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: FormaColors.primary,
          foregroundColor: Colors.black,
          minimumSize: const Size.fromHeight(54),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          minimumSize: const Size.fromHeight(54),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: FormaColors.primary,
        foregroundColor: Colors.black,
        elevation: 6,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1),
    );
  }
}

/// Premium section heading used by the refactored surfaces.
class FormaSectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const FormaSectionTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.3,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: TextStyle(
                    color: scheme.onSurface.withValues(alpha: 0.62),
                    fontSize: 12.5,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}
