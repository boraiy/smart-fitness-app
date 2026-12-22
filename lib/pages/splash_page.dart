import 'package:flutter/material.dart';

import '../app_translation.dart';
import '../services/api_service.dart';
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
  static const Color neonGreen = Color(0xFF86FF3C);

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

    final backgroundColor = isDark
        ? const Color(0xFF07100D)
        : const Color(0xFFF4F7F4);

    final primaryTextColor = isDark ? Colors.white : const Color(0xFF111111);

    final secondaryTextColor = isDark
        ? Colors.white70
        : const Color(0xFF52705F);

    final backgroundGradient = isDark
        ? const [Color(0xFF18251F), Color(0xFF0B1210), Color(0xFF050807)]
        : const [Color(0xFFE8F1EA), Color(0xFFF4F7F4), Colors.white];

    final imageOverlay = isDark
        ? [
            Colors.transparent,
            Colors.black.withValues(alpha: 0.18),
            Colors.black.withValues(alpha: 0.72),
          ]
        : [
            Colors.white.withValues(alpha: 0.02),
            Colors.white.withValues(alpha: 0.04),
            Colors.white.withValues(alpha: 0.10),
          ];

    return Scaffold(
      backgroundColor: backgroundColor,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0.0, -0.15),
                radius: 1.15,
                colors: backgroundGradient,
              ),
            ),
          ),
          Positioned.fill(
            child: Image.asset(
              'assets/images/cbum.png',
              fit: BoxFit.cover,
              alignment: Alignment.center,
            ),
          ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: imageOverlay,
                ),
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(26, 22, 26, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      children: [
                        Text(
                          'FORMA AI',
                          style: TextStyle(
                            color: primaryTextColor,
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(
                                    0xFF07130F,
                                  ).withValues(alpha: 0.90)
                                : Colors.white.withValues(alpha: 0.90),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF1B3B27)
                                  : const Color(0xFFD5E4D8),
                            ),
                          ),
                          child: IconButton(
                            onPressed: widget.onThemeChanged,
                            padding: EdgeInsets.zero,
                            tooltip: isDark ? 'Light Mode' : 'Dark Mode',
                            icon: Icon(
                              isDark
                                  ? Icons.light_mode_outlined
                                  : Icons.dark_mode_outlined,
                              color: isDark
                                  ? neonGreen
                                  : const Color(0xFF111111),
                              size: 21,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _LanguageSwitcher(
                          currentLocale: Localizations.localeOf(context),
                          onLocaleChanged: widget.onLocaleChanged,
                          isDark: isDark,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 60),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: neonGreen.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: neonGreen.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Text(
                      t.aiPowered,
                      textDirection: _getTextDirection(context),
                      style: const TextStyle(
                        color: neonGreen,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: Text(
                      t.mainTitle,
                      textDirection: _getTextDirection(context),
                      textAlign: _getTextAlign(context),
                      style: TextStyle(
                        color: primaryTextColor,
                        fontSize: 38,
                        height: 0.98,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: Text(
                      t.description,
                      textDirection: _getTextDirection(context),
                      textAlign: _getTextAlign(context),
                      style: TextStyle(
                        color: primaryTextColor,
                        fontSize: 15,
                        height: 1.45,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: Text(
                      t.startJourney,
                      textDirection: _getTextDirection(context),
                      textAlign: _getTextAlign(context),
                      style: TextStyle(
                        color: secondaryTextColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_checkingSession)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Center(
                        child: CircularProgressIndicator(color: neonGreen),
                      ),
                    )
                  else ...[
                    SizedBox(
                      width: double.infinity,
                      height: 62,
                      child: ElevatedButton.icon(
                        onPressed: _openLogin,
                        icon: const Icon(Icons.login_rounded),
                        label: Text(
                          Localizations.localeOf(context).languageCode == 'ar'
                              ? 'تسجيل الدخول'
                              : 'Sign in',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: neonGreen,
                          foregroundColor: Colors.black,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 58,
                      child: OutlinedButton.icon(
                        onPressed: _openRegister,
                        icon: const Icon(Icons.person_add_alt_1_rounded),
                        label: Text(
                          Localizations.localeOf(context).languageCode == 'ar'
                              ? 'إنشاء حساب جديد'
                              : 'Create account',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primaryTextColor,
                          backgroundColor: backgroundColor.withValues(
                            alpha: 0.55,
                          ),
                          side: BorderSide(
                            color: neonGreen.withValues(alpha: 0.65),
                            width: 1.4,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    Localizations.localeOf(context).languageCode == 'ar'
                        ? 'مشروع تخرج 2025–2026 • إشراف د. نهال طارق حسن'
                        : 'Graduation Project 2025–2026 • Supervised by Dr. Nehal Tarek Hassan',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: secondaryTextColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  GestureDetector(
                    onTap: () => ApiService.showServerSettingsDialog(context),
                    child: SizedBox(
                      width: double.infinity,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.dns_outlined,
                            color: neonGreen,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              Localizations.localeOf(context).languageCode ==
                                      'ar'
                                  ? 'رابط السيرفر  •  ${ApiService.baseUrl}'
                                  : 'Server URL  •  ${ApiService.baseUrl}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: neonGreen,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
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
        height: 42,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF07130F).withValues(alpha: 0.90)
              : Colors.white.withValues(alpha: 0.90),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? const Color(0xFF1B3B27) : const Color(0xFFD5E4D8),
          ),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFF86FF3C) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        textDirection: TextDirection.ltr,
        style: TextStyle(
          color: selected
              ? Colors.black
              : isDark
              ? Colors.white70
              : Colors.black54,
          fontSize: 11,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
