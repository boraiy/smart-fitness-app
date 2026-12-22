import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'dart:async';

import 'package:flutter/services.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'app_translation.dart';
import 'pages/splash_page.dart';
import 'services/api_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiService.init();
  // Probe the configured server in the background; first frame and the
  // Login/Register choices never wait on the network, and no guest identity
  // is planted — the user signs in for real.
  unawaited(ApiService.detectBestBaseUrl());
  // CV analysis is much more reliable when the sensor orientation is fixed.
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
  ]);
  runApp(const FormaApp());
}

// ============================================================
// FORMA AI APP
// ============================================================

class FormaApp extends StatefulWidget {
  const FormaApp({super.key});

  @override
  State<FormaApp> createState() => _FormaAppState();
}

// ============================================================
// APP STATE
// ============================================================

class _FormaAppState extends State<FormaApp> {
  // ==========================================================
  // Current Language
  // ==========================================================

  Locale? _locale;

  // ==========================================================
  // Current Theme
  // ==========================================================

  ThemeMode _themeMode = ThemeMode.dark;

  // ==========================================================
  // Change Language
  // ==========================================================

  void _changeLanguage(Locale locale) {
    if (!mounted) return;
    setState(() => _locale = locale);
    unawaited(
      SharedPreferences.getInstance().then(
        (prefs) => prefs.setString('app_locale', locale.languageCode),
      ),
    );
  }

  // ==========================================================
  // Toggle Theme
  // ==========================================================

  void _toggleTheme() {
    if (!mounted) return;
    setState(() {
      _themeMode = _themeMode == ThemeMode.dark
          ? ThemeMode.light
          : ThemeMode.dark;
    });
    unawaited(
      SharedPreferences.getInstance().then(
        (prefs) =>
            prefs.setBool('app_dark_theme', _themeMode == ThemeMode.dark),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    unawaited(_restorePreferences());
  }

  Future<void> _restorePreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      final locale = prefs.getString('app_locale');
      if (locale == 'ar' || locale == 'en') _locale = Locale(locale!);
      final dark = prefs.getBool('app_dark_theme');
      if (dark != null) _themeMode = dark ? ThemeMode.dark : ThemeMode.light;
    });
  }

  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,

      title: 'Forma AI',

      // ======================================================
      // Localization
      // ======================================================
      supportedLocales: AppLocalizations.supportedLocales,

      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],

      locale: _locale,

      // ======================================================
      // Locale Resolution
      // ======================================================
      localeResolutionCallback:
          (Locale? deviceLocale, Iterable<Locale> supportedLocales) {
            if (deviceLocale != null) {
              for (final supportedLocale in supportedLocales) {
                if (supportedLocale.languageCode == deviceLocale.languageCode) {
                  return supportedLocale;
                }
              }
            }

            return const Locale('en');
          },

      theme: FormaTheme.light(),
      darkTheme: FormaTheme.dark(),

      // ======================================================
      // CURRENT THEME
      // ======================================================
      themeMode: _themeMode,

      // ======================================================
      // SPLASH PAGE
      // ======================================================
      home: SplashPage(
        onLocaleChanged: _changeLanguage,
        onThemeChanged: _toggleTheme,
      ),
    );
  }
}
