import 'package:flutter/material.dart';

import '../app_translation.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'dashboard_page.dart';
import 'login_page.dart';
import 'register_page.dart';
import 'user_info.dart';

// ============================================================
// FORMA AI - Splash Page
// ============================================================

class SplashPage extends StatefulWidget {
  final ValueChanged<Locale> onLocaleChanged;
  final VoidCallback onThemeChanged;

  const SplashPage({
    super.key,
    required this.onLocaleChanged,
    required this.onThemeChanged,
  });

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    _checkExistingSession();
  }

  bool _checkingSession = true;

  /// Returning user with a real JWT: refresh the profile from the backend,
  /// then route to onboarding or the dashboard. Everyone else stays here
  /// and chooses Login or Register — there is no forced guest mode.
  Future<void> _checkExistingSession() async {
    try {
      if (!await ApiService.hasRealSession()) return;
      final userId = await ApiService.userId();
      if (userId == null) return;

      final result = await ApiService.fetchProfile(userId);
      if (!mounted) return;

      final needsOnboarding = result.success
          ? !ApiService.profileHasMeasurements(
              Map<String, dynamic>.from(result.data as Map),
            )
          : await ApiService.needsOnboarding();
      if (!mounted) return;

      if (needsOnboarding) {
        final fullName = await ApiService.fullName();
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => UserInfoPage(
              userId: userId,
              fullName: fullName,
              onLocaleChanged: widget.onLocaleChanged,
              onThemeChanged: widget.onThemeChanged,
            ),
          ),
        );
      } else {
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
    } finally {
      if (mounted) setState(() => _checkingSession = false);
    }
  }

  void _openLogin() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LoginPage(
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
    );
  }

  void _openRegister() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RegisterPage(
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final t = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    // Cinematic hero: full-bleed athlete photo under a deep-navy wash,
    // brand + controls up top, and every action gathered into one calm
    // bottom sheet. Nothing competes with the two entry actions.
    return Scaffold(
      backgroundColor: FormaColors.darkBackground,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/cbum.png',
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xCC070D18),
                  Color(0x33070D18),
                  Color(0xE6070D18),
                  FormaColors.darkBackground,
                ],
                stops: [0, 0.34, 0.72, 1],
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: SizedBox(
                  height: constraints.maxHeight > 700
                      ? constraints.maxHeight
                      : 700,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Row(
                            children: [
                              const Flexible(
                                child: FormaLogoMark(
                                  size: 38,
                                  showWordmark: true,
                                ),
                              ),
                              const Spacer(),
                              FormaGhostIconButton(
                                icon: isDark
                                    ? Icons.light_mode_outlined
                                    : Icons.dark_mode_outlined,
                                tooltip: isDark ? 'Light mode' : 'Dark mode',
                                onPressed: widget.onThemeChanged,
                              ),
                              const SizedBox(width: 8),
                              _LanguageSwitcher(
                                currentLocale: Localizations.localeOf(context),
                                onLocaleChanged: widget.onLocaleChanged,
                                isDark: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FormaPill(
                              label: t.aiPowered,
                              icon: Icons.auto_awesome_rounded,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              t.mainTitle,
                              textDirection: _getTextDirection(context),
                              textAlign: _getTextAlign(context),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 40,
                                height: 1.04,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              t.description,
                              textDirection: _getTextDirection(context),
                              textAlign: _getTextAlign(context),
                              style: const TextStyle(
                                color: Color(0xFFC4D2E4),
                                fontSize: 14.5,
                                height: 1.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                        decoration: BoxDecoration(
                          color: isDark
                              ? FormaColors.darkSurface.withValues(alpha: 0.94)
                              : Colors.white.withValues(alpha: 0.97),
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                            color: isDark
                                ? FormaColors.darkBorder
                                : FormaColors.lightBorder,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              t.startJourney,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: isDark
                                    ? FormaColors.darkTextMuted
                                    : FormaColors.lightTextMuted,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (_checkingSession)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 14),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: FormaColors.accent,
                                  ),
                                ),
                              )
                            else ...[
                              FormaPrimaryButton(
                                label: isArabic ? 'تسجيل الدخول' : 'Sign in',
                                icon: Icons.login_rounded,
                                onPressed: _openLogin,
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: _openRegister,
                                icon: const Icon(
                                  Icons.person_add_alt_1_rounded,
                                  size: 19,
                                ),
                                label: Text(
                                  isArabic
                                      ? 'إنشاء حساب جديد'
                                      : 'Create account',
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            Text(
                              isArabic
                                  ? 'مشروع تخرج 2025–2026 • إشراف د. نهال طارق حسن'
                                  : 'Graduation Project 2025–2026 • Supervised by Dr. Nehal Tarek Hassan',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: isDark
                                    ? FormaColors.darkTextMuted
                                    : FormaColors.lightTextMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextButton.icon(
                              onPressed: () =>
                                  ApiService.showServerSettingsDialog(context),
                              icon: const Icon(Icons.dns_outlined, size: 15),
                              label: Text(
                                isArabic
                                    ? 'رابط السيرفر  •  ${ApiService.baseUrl}'
                                    : 'Server URL  •  ${ApiService.baseUrl}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

TextDirection _getTextDirection(BuildContext context) {
  final locale = Localizations.localeOf(context);
  if (locale.languageCode == 'ar') {
    return TextDirection.rtl;
  }
  return TextDirection.ltr;
}

TextAlign _getTextAlign(BuildContext context) {
  final locale = Localizations.localeOf(context);
  if (locale.languageCode == 'ar') {
    return TextAlign.right;
  }
  return TextAlign.left;
}

class _LanguageSwitcher extends StatelessWidget {
  final Locale currentLocale;
  final ValueChanged<Locale> onLocaleChanged;
  final bool isDark;

  const _LanguageSwitcher({
    required this.currentLocale,
    required this.onLocaleChanged,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final isArabic = currentLocale.languageCode == 'ar';

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        height: 38,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: FormaColors.darkSurface.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: FormaColors.darkBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: () {
                if (isArabic) {
                  onLocaleChanged(const Locale('en'));
                }
              },
              child: _LanguageItem(
                text: 'EN',
                selected: !isArabic,
                isDark: isDark,
              ),
            ),
            const SizedBox(width: 2),
            GestureDetector(
              onTap: () {
                if (!isArabic) {
                  onLocaleChanged(const Locale('ar'));
                }
              },
              child: _LanguageItem(
                text: 'AR',
                selected: isArabic,
                isDark: isDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageItem extends StatelessWidget {
  final String text;
  final bool selected;
  final bool isDark;

  const _LanguageItem({
    required this.text,
    required this.selected,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? FormaColors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        textDirection: TextDirection.ltr,
        style: TextStyle(
          color: selected ? FormaColors.onPrimary : Colors.white70,
          fontSize: 11,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
