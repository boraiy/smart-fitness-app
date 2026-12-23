import 'package:flutter/material.dart';

/// Forma AI design system — premium redesign (defense build).
///
/// Identity: refined dark navy / charcoal surfaces, a calm teal for
/// information and AI surfaces, and a restrained lime reserved for the
/// single primary action on a screen. Light mode mirrors the same system
/// on a cool off-white. Every screen reads colour, type, spacing and
/// component shape from here so the app reads as one product.
///
/// Rules that keep it premium rather than neon:
///  * Lime is an accent, never a background wash or body text colour.
///  * Cards are flat charcoal/navy with a hairline border — no glow,
///    no heavy shadow, one radius family (see [FormaRadii]).
///  * Type does the hierarchy: large tight titles, quiet muted support
///    text, small uppercase eyebrow labels.
abstract final class FormaColors {
  /// Restrained lime — primary actions and selected states only.
  static const Color primary = Color(0xFFB7E04A);
  static const Color primaryDark = Color(0xFF5C8A12);
  static const Color onPrimary = Color(0xFF101A05);

  /// Calm teal — AI, information, secondary emphasis.
  static const Color accent = Color(0xFF2FD3BE);
  static const Color accentDark = Color(0xFF0B7C74);

  static const Color warning = Color(0xFFF2B04A);
  static const Color danger = Color(0xFFFF7A66);

  // Dark: deep navy-charcoal ramp.
  static const Color darkBackground = Color(0xFF070D18);
  static const Color darkSurface = Color(0xFF0E1728);
  static const Color darkSurfaceMuted = Color(0xFF142036);
  static const Color darkSurfaceRaised = Color(0xFF1A2947);
  static const Color darkBorder = Color(0xFF22314F);
  static const Color darkText = Color(0xFFF2F6FC);
  static const Color darkTextMuted = Color(0xFF93A4BC);

  // Light: cool off-white ramp, same navy ink.
  static const Color lightBackground = Color(0xFFF4F7FA);
  static const Color lightSurface = Colors.white;
  static const Color lightSurfaceMuted = Color(0xFFEAEEF4);
  static const Color lightBorder = Color(0xFFDCE4EE);
  static const Color lightText = Color(0xFF0C1A2E);
  static const Color lightTextMuted = Color(0xFF5B6B82);

  static const Color formaBlue = Color(0xFF3E6BE0);
  static const Color formaTeal = Color(0xFF0E8C84);
  static const Color formaNavy = Color(0xFF0A1730);

  /// Deep navy → teal wash for hero surfaces (splash, dashboard header,
  /// AI coach). Deliberately dark and quiet; content sits on top in white.
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0A1730), Color(0xFF0C2A3A), Color(0xFF0A4A4A)],
  );

  /// Lime → teal, used only inside the primary button / coach FAB.
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [primary, Color(0xFF7ED957), accent],
  );
}

/// One spacing scale for the whole app (4-pt based).
abstract final class FormaSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// Standard horizontal page gutter.
  static const double page = 20;
}

/// One radius family: cards 20, controls 14–16, pills fully round.
abstract final class FormaRadii {
  static const double card = 20;
  static const double control = 15;
  static const double small = 12;
  static const double pill = 999;
}

abstract final class FormaTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final text = isDark ? FormaColors.darkText : FormaColors.lightText;
    final muted = isDark
        ? FormaColors.darkTextMuted
        : FormaColors.lightTextMuted;
    final border = isDark ? FormaColors.darkBorder : FormaColors.lightBorder;
    final surface = isDark ? FormaColors.darkSurface : FormaColors.lightSurface;
    final surfaceMuted = isDark
        ? FormaColors.darkSurfaceMuted
        : FormaColors.lightSurfaceMuted;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: FormaColors.primary,
      onPrimary: FormaColors.onPrimary,
      secondary: isDark ? FormaColors.accent : FormaColors.accentDark,
      onSecondary: isDark ? const Color(0xFF04211D) : Colors.white,
      error: FormaColors.danger,
      onError: const Color(0xFF2A0B06),
      surface: surface,
      onSurface: text,
      surfaceContainerHighest: surfaceMuted,
      onSurfaceVariant: muted,
      outline: border,
      outlineVariant: border.withValues(alpha: 0.6),
    );

    final textTheme = TextTheme(
      displaySmall: TextStyle(
        color: text,
        fontSize: 34,
        height: 1.08,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
      ),
      headlineMedium: TextStyle(
        color: text,
        fontSize: 26,
        height: 1.15,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
      ),
      headlineSmall: TextStyle(
        color: text,
        fontSize: 21,
        height: 1.2,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.35,
      ),
      titleLarge: TextStyle(
        color: text,
        fontSize: 18,
        height: 1.25,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.25,
      ),
      titleMedium: TextStyle(
        color: text,
        fontSize: 15.5,
        height: 1.3,
        fontWeight: FontWeight.w700,
      ),
      bodyLarge: TextStyle(color: text, fontSize: 15.5, height: 1.45),
      bodyMedium: TextStyle(color: text, fontSize: 14, height: 1.45),
      bodySmall: TextStyle(color: muted, fontSize: 12.5, height: 1.4),
      labelLarge: TextStyle(
        color: text,
        fontSize: 14.5,
        fontWeight: FontWeight.w800,
      ),
      labelMedium: TextStyle(
        color: muted,
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
      ),
    );

    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(FormaRadii.control),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      brightness: brightness,
      colorScheme: scheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: isDark
          ? FormaColors.darkBackground
          : FormaColors.lightBackground,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Roboto',
          color: text,
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FormaRadii.card),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceMuted,
        hintStyle: TextStyle(color: muted, fontSize: 14),
        labelStyle: TextStyle(color: muted, fontSize: 14),
        prefixIconColor: muted,
        suffixIconColor: muted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: inputBorder(border),
        enabledBorder: inputBorder(border),
        focusedBorder: inputBorder(FormaColors.accent, 1.6),
        errorBorder: inputBorder(FormaColors.danger),
        focusedErrorBorder: inputBorder(FormaColors.danger, 1.6),
        errorStyle: const TextStyle(
          color: FormaColors.danger,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: FormaColors.primary,
          foregroundColor: FormaColors.onPrimary,
          minimumSize: const Size.fromHeight(54),
          elevation: 0,
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FormaRadii.control),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: FormaColors.primary,
          foregroundColor: FormaColors.onPrimary,
          minimumSize: const Size.fromHeight(54),
          elevation: 0,
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FormaRadii.control),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          minimumSize: const Size.fromHeight(54),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FormaRadii.control),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: isDark ? FormaColors.accent : FormaColors.accentDark,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceMuted,
        selectedColor: FormaColors.primary.withValues(alpha: 0.18),
        side: BorderSide(color: border),
        labelStyle: TextStyle(
          fontFamily: 'Roboto',
          color: text,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FormaRadii.pill),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: FormaColors.primary,
        foregroundColor: FormaColors.onPrimary,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark
            ? FormaColors.darkSurfaceRaised
            : FormaColors.formaNavy,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: FormaColors.accent,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: FormaColors.accent,
        thumbColor: FormaColors.primary,
        inactiveTrackColor: border,
        overlayColor: FormaColors.accent.withValues(alpha: 0.16),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? FormaColors.onPrimary
              : muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? FormaColors.primary
              : surfaceMuted,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
    );
  }
}

/// Quiet page backdrop: deep navy-charcoal with a soft teal wash at the
/// top. Used behind every main surface instead of flat black/green.
class FormaBackground extends StatelessWidget {
  final Widget child;

  const FormaBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [
                  Color(0xFF0B1626),
                  FormaColors.darkBackground,
                  Color(0xFF05090F),
                ]
              : const [
                  Color(0xFFE9F0F6),
                  FormaColors.lightBackground,
                  FormaColors.lightBackground,
                ],
          stops: const [0, 0.42, 1],
        ),
      ),
      child: child,
    );
  }
}

/// The one card shape used across the app: flat surface, hairline border,
/// 20-radius, generous padding.
class FormaCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;

  const FormaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(FormaSpacing.xl),
    this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(FormaRadii.card);
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? theme.colorScheme.surface,
        borderRadius: radius,
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: child,
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, borderRadius: radius, child: content),
    );
  }
}

/// Primary action: lime→teal gradient pill-rect, dark ink, optional icon
/// and inline loading state. Exactly one per screen.
class FormaPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final double height;

  const FormaPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.height = 56,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: FormaColors.primaryGradient,
          borderRadius: BorderRadius.circular(FormaRadii.control),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: enabled ? onPressed : null,
            borderRadius: BorderRadius.circular(FormaRadii.control),
            child: SizedBox(
              height: height,
              child: Center(
                child: loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.6,
                          color: FormaColors.onPrimary,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (icon != null) ...[
                            Icon(icon, size: 20, color: FormaColors.onPrimary),
                            const SizedBox(width: 9),
                          ],
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: FormaColors.onPrimary,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.1,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small uppercase eyebrow label above a title (e.g. "TODAY", "AI COACH").
class FormaEyebrow extends StatelessWidget {
  final String text;
  final Color? color;

  const FormaEyebrow(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        color: color ?? (isDark ? FormaColors.accent : FormaColors.accentDark),
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.6,
      ),
    );
  }
}

/// Rounded square icon badge in teal/lime tint — the app's icon language.
class FormaIconBadge extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final double size;

  const FormaIconBadge({
    super.key,
    required this.icon,
    this.color,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint =
        color ?? (isDark ? FormaColors.accent : FormaColors.accentDark);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: isDark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: tint.withValues(alpha: 0.28)),
      ),
      child: Icon(icon, color: tint, size: size * 0.5),
    );
  }
}

/// Quiet pill for statuses/tags (Home, Gym, level, day…).
class FormaPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;

  const FormaPill({
    super.key,
    required this.label,
    this.icon,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = selected
        ? FormaColors.onPrimary
        : theme.colorScheme.onSurfaceVariant;
    final pill = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: selected
            ? FormaColors.primary
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(FormaRadii.pill),
        border: Border.all(
          color: selected ? FormaColors.primary : theme.colorScheme.outline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return pill;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(FormaRadii.pill),
      child: pill,
    );
  }
}

/// Inline, human-readable error banner for auth and form surfaces.
/// Shows the real message from the backend — never a raw exception.
class FormaErrorBanner extends StatelessWidget {
  final String message;

  const FormaErrorBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: FormaColors.danger.withValues(alpha: isDark ? 0.14 : 0.09),
        borderRadius: BorderRadius.circular(FormaRadii.control),
        border: Border.all(color: FormaColors.danger.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: FormaColors.danger,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: isDark
                    ? const Color(0xFFFFB4A6)
                    : const Color(0xFF9C2B1B),
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Brand mark: gradient rounded square with a pulse/activity glyph,
/// optionally followed by the FORMA AI wordmark. Always LTR.
class FormaLogoMark extends StatelessWidget {
  final double size;
  final bool showWordmark;
  final bool onDark;

  const FormaLogoMark({
    super.key,
    this.size = 46,
    this.showWordmark = false,
    this.onDark = true,
  });

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: FormaColors.primaryGradient,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(
        Icons.monitor_heart_rounded,
        color: FormaColors.onPrimary,
        size: size * 0.56,
      ),
    );
    if (!showWordmark) return mark;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            mark,
            const SizedBox(width: 12),
            Text(
              'FORMA AI',
              maxLines: 1,
              style: TextStyle(
                color: onDark ? Colors.white : FormaColors.lightText,
                fontSize: size * 0.40,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Premium section heading: eyebrow + title + quiet subtitle + trailing.
class FormaSectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? eyebrow;
  final Widget? trailing;

  const FormaSectionTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.eyebrow,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) ...[
                FormaEyebrow(eyebrow!),
                const SizedBox(height: 6),
              ],
              Text(title, style: theme.textTheme.titleLarge),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 12.5,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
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

/// Standard page header for main surfaces: eyebrow, large title,
/// subtitle, and trailing actions (language / theme / avatar…).
class FormaPageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? eyebrow;
  final List<Widget> actions;

  const FormaPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.eyebrow,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) ...[
                FormaEyebrow(eyebrow!),
                const SizedBox(height: 7),
              ],
              Text(title, style: theme.textTheme.headlineMedium),
              if (subtitle != null) ...[
                const SizedBox(height: 5),
                Text(
                  subtitle!,
                  style: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 13,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
        ...actions,
      ],
    );
  }
}

/// Circular ghost icon button used for header actions (theme, language,
/// back). Hairline border, muted surface, no glow.
class FormaGhostIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;

  const FormaGhostIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 42,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final button = Material(
      color: theme.colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.colorScheme.outline),
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: 20, color: theme.colorScheme.onSurface),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}
