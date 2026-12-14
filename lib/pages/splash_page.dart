import 'package:flutter/material.dart';

import '../app_translation.dart';
import '../services/api_service.dart';
import 'dashboard_page.dart';
import 'user_info.dart';

// ============================================================
// FIT PRO - Splash Page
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
  static const Color neonGreen = Color(0xFF7CFF00);

  @override
  void initState() {
    super.initState();
    _checkExistingSession();
  }

  Future<void> _checkExistingSession() async {
    final saved = await ApiService.isOnboardingComplete();
    final profile = await ApiService.cachedProfile();
    if (!mounted) return;

    if (saved && profile != null) {
      await ApiService.ensurePlan();
      if (!mounted) return;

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
                          'FIT PRO',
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
                                ? const Color(0xFF07130F).withValues(alpha: 0.90)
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
                  SizedBox(
                    width: double.infinity,
                    height: 66,
                    child: ElevatedButton(
                      onPressed: () async {
                        final saved = await ApiService.isOnboardingComplete();
                        final profile = await ApiService.cachedProfile();

                        if (!context.mounted) return;

                        if (saved && profile != null) {
                          await ApiService.ensurePlan();

                          if (!context.mounted) return;

                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DashboardPage(
                                onLocaleChanged: widget.onLocaleChanged,
                                onThemeChanged: widget.onThemeChanged,
                              ),
                            ),
                          );
                          return;
                        }

                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) {
                              return UserInfoPage(
                                userId: ApiService.guestUserId,
                                fullName: 'Guest Athlete',
                                onLocaleChanged: widget.onLocaleChanged,
                                onThemeChanged: widget.onThemeChanged,
                              );
                            },
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: neonGreen,
                        foregroundColor: Colors.black,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                      child: Text(
                        t.getStarted,
                        textDirection: _getTextDirection(context),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  GestureDetector(
                    onTap: () =>
                        ApiService.showServerSettingsDialog(context),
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
                              'Backend server settings  •  ${ApiService.baseUrl}',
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
        color: selected ? const Color(0xFF7CFF00) : Colors.transparent,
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
