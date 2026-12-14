import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';

import 'app_translation.dart';
import 'pages/splash_page.dart';
import 'services/api_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiService.init();
  // The phone may be on a real device, where 10.0.2.2 is unreachable. Probe
  // the known URLs once so the model request reaches the running backend.
  await ApiService.detectBestBaseUrl();
  // Auth is disabled for now; keep a guest session so the model and CV flows
  // can be tested without the login/register screens.
  await ApiService.ensureGuestSession();
  // CV analysis is much more reliable when the sensor orientation is fixed.
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
  ]);
  runApp(const FitProApp());
}

// ============================================================
// FIT PRO APP
// ============================================================

class FitProApp extends StatefulWidget {
  const FitProApp({super.key});

  @override
  State<FitProApp> createState() => _FitProAppState();
}

// ============================================================
// APP STATE
// ============================================================

class _FitProAppState extends State<FitProApp> {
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

    setState(() {
      _locale = locale;
    });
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
  }

  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,

      title: 'Fit Pro',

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

      localeResolutionCallback: (
          Locale? deviceLocale,
          Iterable<Locale> supportedLocales,
          ) {
        if (deviceLocale != null) {
          for (final supportedLocale in supportedLocales) {
            if (supportedLocale.languageCode ==
                deviceLocale.languageCode) {
              return supportedLocale;
            }
          }
        }

        return const Locale('en');
      },

      // ======================================================
      // LIGHT THEME
      // ======================================================

      theme: ThemeData(
        brightness: Brightness.light,

        scaffoldBackgroundColor:
        const Color(0xFFF4F7F4),

        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF7CFF00),
          brightness: Brightness.light,
        ),

        useMaterial3: true,
      ),

      // ======================================================
      // DARK THEME
      // ======================================================

      darkTheme: ThemeData(
        brightness: Brightness.dark,

        scaffoldBackgroundColor:
        const Color(0xFF07100D),

        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF7CFF00),
          brightness: Brightness.dark,
        ),

        useMaterial3: true,
      ),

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