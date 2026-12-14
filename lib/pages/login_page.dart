import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_translation.dart';
import '../services/api_service.dart';
import 'dashboard_page.dart';
import 'register_page.dart';

/// ============================================================
/// FIT PRO - Login Page
/// ============================================================
/// شاشة تسجيل الدخول.
///
/// تدعم:
/// - Dark Mode / Light Mode
/// - العربية / الإنجليزية
/// - RTL / LTR
/// - Responsive Design
/// - إظهار وإخفاء كلمة المرور
///
/// بعد تسجيل الدخول:
/// Login → Dashboard
/// ============================================================

class LoginPage extends StatefulWidget {
  // ==========================================================
  // Callbacks
  // ==========================================================

  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;

  const LoginPage({
    super.key,
    this.onLocaleChanged,
    this.onThemeChanged,
  });

  // ==========================================================
  // Neon Green
  // ==========================================================

  static const Color neonGreen = Color(0xFF72FF00);

  @override
  State<LoginPage> createState() => _LoginPageState();
}

/// ============================================================
/// Login State
/// ============================================================

class _LoginPageState extends State<LoginPage> {
  bool _obscurePassword = true;

  // ==========================================================
  // Form
  // ==========================================================

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ==========================================================
  // Sign In
  // ==========================================================

  Future<void> _signIn() async {
    FocusScope.of(context).unfocus();

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = 'Enter your email and password.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final result = await ApiService.login(
      email: email,
      password: password,
    );

    if (!mounted) return;

    if (!result.success) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = result.message;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: const Color(0xFFB00020),
        ),
      );

      return;
    }

    final data = result.data;
    if (data is Map) {
      await ApiService.saveSession(
        Map<String, dynamic>.from(data),
      );
    }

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

  // ==========================================================
  // Server Settings
  // ==========================================================

  Future<void> _openServerSettings() async {
    final controller = TextEditingController(text: ApiService.baseUrl);

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Backend server'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Use 10.0.2.2 for the Android emulator, or the computer LAN IP '
                'for a real phone (for example http://192.168.1.20:8000).',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'API base URL',
                  hintText: 'http://192.168.1.20:8000',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                controller.text,
              ),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (result == null || result.trim().isEmpty) return;

    await ApiService.setBaseUrl(result);

    if (!mounted) return;

    final connected = await ApiService.testConnection();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          connected
              ? 'Connected to ${ApiService.baseUrl}'
              : 'Saved ${ApiService.baseUrl} but the server did not respond.',
        ),
        backgroundColor:
        connected ? const Color(0xFF1B5E20) : const Color(0xFFB00020),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);

    // ========================================================
    // Theme
    // ========================================================

    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    // ========================================================
    // Dynamic Colors
    // ========================================================

    final backgroundColor = isDark
        ? const Color(0xFF020B08)
        : const Color(0xFFF5F8F5);

    final cardColor = isDark
        ? const Color(0xFF091712)
        : Colors.white;

    final borderColor = isDark
        ? const Color(0xFF1B3B27)
        : const Color(0xFFD5E4D8);

    final primaryTextColor = isDark
        ? Colors.white
        : const Color(0xFF111111);

    final secondaryTextColor = isDark
        ? const Color(0xFF8AAE9C)
        : const Color(0xFF52705F);

    // ========================================================
    // System UI
    // ========================================================

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: backgroundColor,
        statusBarIconBrightness:
        isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness:
        isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: backgroundColor,
        systemNavigationBarIconBrightness:
        isDark ? Brightness.light : Brightness.dark,
      ),
    );

    return Scaffold(
      backgroundColor: backgroundColor,

      body: SafeArea(
        child: Stack(
          children: [
            // ==================================================
            // Grid Background
            // ==================================================

            Positioned.fill(
              child: _GridBackground(
                isDark: isDark,
              ),
            ),

            // ==================================================
            // Main Content
            // ==================================================

            Positioned.fill(
              child: SingleChildScrollView(
                physics:
                const BouncingScrollPhysics(),

                child: Padding(
                  padding:
                  const EdgeInsets.fromLTRB(
                    24,
                    14,
                    24,
                    28,
                  ),

                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,

                    children: [
                      // ==================================================
                      // HEADER
                      // ==================================================

                      SizedBox(
                        height: 62,

                        child: Stack(
                          alignment:
                          Alignment.center,

                          children: [
                            // =================================================
                            // BACK BUTTON
                            // =================================================

                            Align(
                              alignment:
                              Alignment.centerLeft,

                              child: SizedBox(
                                width: 40,
                                height: 40,

                                child: IconButton(
                                  onPressed: () {
                                    Navigator.pop(
                                      context,
                                    );
                                  },

                                  padding:
                                  EdgeInsets.zero,

                                  // السهم ثابت ناحية الشمال
                                  icon: const Icon(
                                    Icons.chevron_left,
                                    textDirection:
                                    TextDirection.ltr,
                                    size: 25,
                                  ),

                                  color:
                                  primaryTextColor,

                                  style:
                                  IconButton
                                      .styleFrom(
                                    backgroundColor:
                                    cardColor,

                                    side:
                                    BorderSide(
                                      color:
                                      borderColor,
                                    ),

                                    shape:
                                    RoundedRectangleBorder(
                                      borderRadius:
                                      BorderRadius
                                          .circular(
                                        12,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // =================================================
                            // FIT PRO LOGO
                            // =================================================

                            _FitProLogo(
                              isDark: isDark,
                            ),

                            // =================================================
                            // SERVER SETTINGS
                            // =================================================

                            Align(
                              alignment:
                              Alignment.centerRight,

                              child: SizedBox(
                                width: 40,
                                height: 40,

                                child: IconButton(
                                  onPressed: _openServerSettings,
                                  tooltip: 'Backend server',

                                  padding:
                                  EdgeInsets.zero,

                                  icon: const Icon(
                                    Icons.dns_outlined,
                                    size: 20,
                                  ),

                                  color:
                                  primaryTextColor,

                                  style:
                                  IconButton.styleFrom(
                                    backgroundColor:
                                    cardColor,

                                    side:
                                    BorderSide(
                                      color:
                                      borderColor,
                                    ),

                                    shape:
                                    RoundedRectangleBorder(
                                      borderRadius:
                                      BorderRadius.circular(
                                        12,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 42),

                      // ==================================================
                      // WELCOME
                      // ==================================================

                      Text(
                        t.welcomeBack,

                        textDirection:
                        _getTextDirection(
                          context,
                        ),

                        textAlign:
                        _getTextAlign(
                          context,
                        ),

                        style: TextStyle(
                          color:
                          primaryTextColor,
                          fontSize: 32,
                          height: 1.05,
                          fontWeight:
                          FontWeight.w900,
                          letterSpacing: -1.1,
                        ),
                      ),

                      const SizedBox(height: 12),

                      // ==================================================
                      // DESCRIPTION
                      // ==================================================

                      Text(
                        t.loginDescription,

                        textDirection:
                        _getTextDirection(
                          context,
                        ),

                        textAlign:
                        _getTextAlign(
                          context,
                        ),

                        style: TextStyle(
                          color:
                          secondaryTextColor,
                          fontSize: 14,
                          height: 1.4,
                          fontWeight:
                          FontWeight.w500,
                        ),
                      ),

                      const SizedBox(height: 32),

                      // ==================================================
                      // EMAIL
                      // ==================================================

                      _FieldTitle(
                        text:
                        t.email.toUpperCase(),
                      ),

                      const SizedBox(height: 9),

                      TextField(
                        controller: _emailController,

                        keyboardType:
                        TextInputType
                            .emailAddress,

                        cursorColor:
                        LoginPage
                            .neonGreen,

                        style: TextStyle(
                          color:
                          primaryTextColor,
                          fontSize: 14,
                          fontWeight:
                          FontWeight.w500,
                        ),

                        decoration:
                        _inputDecoration(
                          hintText:
                          t.enterEmail,
                          icon:
                          Icons.mail_outline,
                          cardColor:
                          cardColor,
                          borderColor:
                          borderColor,
                          secondaryTextColor:
                          secondaryTextColor,
                        ),
                      ),

                      const SizedBox(height: 17),

                      // ==================================================
                      // PASSWORD
                      // ==================================================

                      _FieldTitle(
                        text:
                        t.password.toUpperCase(),
                      ),

                      const SizedBox(height: 9),

                      TextField(
                        controller: _passwordController,

                        obscureText:
                        _obscurePassword,

                        cursorColor:
                        LoginPage
                            .neonGreen,

                        style: TextStyle(
                          color:
                          primaryTextColor,
                          fontSize: 14,
                          fontWeight:
                          FontWeight.w500,
                        ),

                        decoration:
                        _inputDecoration(
                          hintText:
                          t.enterPassword,

                          icon:
                          Icons.lock_outline,

                          cardColor:
                          cardColor,

                          borderColor:
                          borderColor,

                          secondaryTextColor:
                          secondaryTextColor,

                          suffixIcon:
                          IconButton(
                            onPressed: () {
                              setState(() {
                                _obscurePassword =
                                !_obscurePassword;
                              });
                            },

                            icon: Icon(
                              _obscurePassword
                                  ? Icons
                                  .visibility_outlined
                                  : Icons
                                  .visibility_off_outlined,

                              color:
                              secondaryTextColor,

                              size: 20,
                            ),
                          ),
                        ),
                      ),

                      // ==================================================
                      // FORGOT PASSWORD
                      // ==================================================

                      Align(
                        alignment:
                        AlignmentDirectional
                            .centerEnd,

                        child: TextButton(
                          onPressed: () {},

                          style:
                          TextButton.styleFrom(
                            padding:
                            const EdgeInsets
                                .only(
                              top: 10,
                              left: 4,
                              right: 0,
                              bottom: 0,
                            ),

                            minimumSize:
                            Size.zero,

                            tapTargetSize:
                            MaterialTapTargetSize
                                .shrinkWrap,
                          ),

                          child: Text(
                            t.forgotPassword,

                            textDirection:
                            _getTextDirection(
                              context,
                            ),

                            style:
                            const TextStyle(
                              color:
                              LoginPage
                                  .neonGreen,
                              fontSize: 12,
                              fontWeight:
                              FontWeight.w800,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 32),

                      // ==================================================
                      // SERVER ERROR
                      // ==================================================

                      if (_errorMessage != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFB00020)
                                .withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(0xFFB00020)
                                  .withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            _errorMessage!,
                            textDirection: _getTextDirection(context),
                            style: const TextStyle(
                              color: Color(0xFFFF5C6C),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],

                      // ==================================================
                      // LOGIN BUTTON
                      // ==================================================

                      SizedBox(
                        width: double.infinity,
                        height: 58,

                        child: DecoratedBox(
                          decoration:
                          BoxDecoration(
                            borderRadius:
                            BorderRadius
                                .circular(
                              18,
                            ),

                            boxShadow: [
                              BoxShadow(
                                color:
                                LoginPage
                                    .neonGreen
                                    .withValues(
                                  alpha: isDark
                                      ? 0.35
                                      : 0.20,
                                ),

                                blurRadius:
                                isDark
                                    ? 25
                                    : 15,

                                spreadRadius: 2,

                                offset:
                                const Offset(
                                  0,
                                  7,
                                ),
                              ),
                            ],
                          ),

                          child:
                          ElevatedButton(
                            // ==================================================
                            // LOGIN → BACKEND → DASHBOARD (HOME)
                            // ==================================================

                            onPressed:
                            _isSubmitting ? null : _signIn,

                            style:
                            ElevatedButton
                                .styleFrom(
                              backgroundColor:
                              LoginPage
                                  .neonGreen,

                              foregroundColor:
                              Colors.black,

                              elevation: 0,

                              shape:
                              RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius
                                    .circular(
                                  18,
                                ),
                              ),
                            ),

                            child: _isSubmitting
                                ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.black,
                              ),
                            )
                                : Row(
                              mainAxisAlignment:
                              MainAxisAlignment
                                  .center,

                              children: [
                                Text(
                                  t.login
                                      .toUpperCase(),

                                  textDirection:
                                  _getTextDirection(
                                    context,
                                  ),

                                  style:
                                  const TextStyle(
                                    color:
                                    Colors.black,
                                    fontSize: 14,
                                    fontWeight:
                                    FontWeight
                                        .w900,
                                    letterSpacing:
                                    1.5,
                                  ),
                                ),

                                const SizedBox(
                                  width: 10,
                                ),

                                const Text(
                                  '→',

                                  style:
                                  TextStyle(
                                    color:
                                    Colors.black,
                                    fontSize: 23,
                                    height: 1,
                                    fontWeight:
                                    FontWeight
                                        .w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 35),

                      // ==================================================
                      // OR
                      // ==================================================

                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 1,
                              color:
                              borderColor,
                            ),
                          ),

                          Padding(
                            padding:
                            const EdgeInsets
                                .symmetric(
                              horizontal: 14,
                            ),

                            child: Text(
                              t.or,

                              style: TextStyle(
                                color:
                                secondaryTextColor,
                                fontSize: 11,
                                fontWeight:
                                FontWeight.w600,
                                letterSpacing: 1,
                              ),
                            ),
                          ),

                          Expanded(
                            child: Container(
                              height: 1,
                              color:
                              borderColor,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // ==================================================
                      // GOOGLE
                      // ==================================================

                      _SocialButton(
                        icon:
                        const _GoogleIcon(),

                        text:
                        t.continueWithGoogle,

                        cardColor:
                        cardColor,

                        borderColor:
                        borderColor,

                        textColor:
                        primaryTextColor,
                      ),

                      const SizedBox(height: 12),

                      // ==================================================
                      // APPLE
                      // ==================================================

                      _SocialButton(
                        icon: Icon(
                          Icons.apple,
                          color:
                          primaryTextColor,
                          size: 20,
                        ),

                        text:
                        t.continueWithApple,

                        cardColor:
                        cardColor,

                        borderColor:
                        borderColor,

                        textColor:
                        primaryTextColor,
                      ),

                      const SizedBox(height: 40),

                      // ==================================================
                      // SIGN UP
                      // ==================================================

                      Center(
                        child: TextButton(
                          onPressed: () {
                            // ==================================================
                            // LOGIN → REGISTER
                            // ==================================================

                            Navigator.push(
                              context,

                              MaterialPageRoute(
                                builder: (context) {
                                  return RegisterPage(
                                    onLocaleChanged:
                                    widget.onLocaleChanged,

                                    onThemeChanged:
                                    widget.onThemeChanged,
                                  );
                                },
                              ),
                            );
                          },

                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize:
                            MaterialTapTargetSize.shrinkWrap,
                          ),

                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text:
                                  t.dontHaveAccount,

                                  style: TextStyle(
                                    color:
                                    secondaryTextColor,
                                    fontSize: 12,
                                    fontWeight:
                                    FontWeight.w500,
                                  ),
                                ),

                                const TextSpan(
                                  text: ' ',
                                ),

                                TextSpan(
                                  text:
                                  t.signUp,

                                  style:
                                  const TextStyle(
                                    color:
                                    LoginPage
                                        .neonGreen,
                                    fontSize: 12,
                                    fontWeight:
                                    FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),

                            textDirection:
                            _getTextDirection(
                              context,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Input Decoration
// ============================================================

InputDecoration _inputDecoration({
  required String hintText,
  required IconData icon,
  required Color cardColor,
  required Color borderColor,
  required Color secondaryTextColor,
  Widget? suffixIcon,
}) {
  return InputDecoration(
    hintText: hintText,

    hintStyle: TextStyle(
      color: secondaryTextColor,
      fontSize: 14,
      fontWeight: FontWeight.w500,
    ),

    prefixIcon: Icon(
      icon,
      color: secondaryTextColor,
      size: 19,
    ),

    suffixIcon: suffixIcon,

    filled: true,

    fillColor: cardColor,

    contentPadding:
    const EdgeInsets.symmetric(
      horizontal: 16,
      vertical: 18,
    ),

    enabledBorder:
    OutlineInputBorder(
      borderRadius:
      BorderRadius.circular(17),

      borderSide: BorderSide(
        color: borderColor,
        width: 1,
      ),
    ),

    focusedBorder:
    OutlineInputBorder(
      borderRadius:
      BorderRadius.circular(17),

      borderSide:
      const BorderSide(
        color: LoginPage.neonGreen,
        width: 1.2,
      ),
    ),
  );
}

// ============================================================
// Field Title
// ============================================================

class _FieldTitle
    extends StatelessWidget {
  final String text;

  const _FieldTitle({
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,

      textDirection:
      _getTextDirection(context),

      textAlign:
      _getTextAlign(context),

      style: const TextStyle(
        color: Color(0xFF4C9E00),
        fontSize: 12,
        fontWeight:
        FontWeight.w900,
        letterSpacing: 0.8,
      ),
    );
  }
}

// ============================================================
// FIT PRO LOGO
// ============================================================

class _FitProLogo
    extends StatelessWidget {
  final bool isDark;

  const _FitProLogo({
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: 'FIT ',

            style: TextStyle(
              color: isDark
                  ? Colors.white
                  : const Color(
                0xFF111111,
              ),

              fontSize: 18,
              fontWeight:
              FontWeight.w900,
              letterSpacing: 3.2,
            ),
          ),

          const TextSpan(
            text: 'PRO',

            style: TextStyle(
              color:
              LoginPage.neonGreen,

              fontSize: 18,
              fontWeight:
              FontWeight.w900,
              letterSpacing: 3.2,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Social Button
// ============================================================

class _SocialButton
    extends StatelessWidget {
  final Widget icon;
  final String text;
  final Color cardColor;
  final Color borderColor;
  final Color textColor;

  const _SocialButton({
    required this.icon,
    required this.text,
    required this.cardColor,
    required this.borderColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,

      child: OutlinedButton(
        onPressed: () {},

        style:
        OutlinedButton.styleFrom(
          backgroundColor:
          cardColor,

          side: BorderSide(
            color: borderColor,
            width: 1,
          ),

          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              16,
            ),
          ),

          padding:
          const EdgeInsets.symmetric(
            horizontal: 16,
          ),
        ),

        child: Row(
          mainAxisAlignment:
          MainAxisAlignment.center,

          children: [
            icon,

            const SizedBox(width: 11),

            Text(
              text,

              textDirection:
              _getTextDirection(
                context,
              ),

              style: TextStyle(
                color: textColor,
                fontSize: 13,
                fontWeight:
                FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Google Icon
// ============================================================

class _GoogleIcon
    extends StatelessWidget {
  const _GoogleIcon();

  @override
  Widget build(BuildContext context) {
    return const Text(
      'G',

      style: TextStyle(
        fontSize: 19,
        fontWeight:
        FontWeight.w900,
        color:
        Color(0xFF4285F4),
      ),
    );
  }
}

// ============================================================
// Grid Background
// ============================================================

class _GridBackground
    extends StatelessWidget {
  final bool isDark;

  const _GridBackground({
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter:
      _GridPainter(
        isDark: isDark,
      ),
    );
  }
}

// ============================================================
// Grid Painter
// ============================================================

class _GridPainter
    extends CustomPainter {
  final bool isDark;

  const _GridPainter({
    required this.isDark,
  });

  @override
  void paint(
      Canvas canvas,
      Size size,
      ) {
    const double gridSize = 32;

    final paint = Paint()
      ..color = isDark
          ? const Color(0xFF0D2118)
          .withValues(alpha: 0.55)
          : const Color(0xFFDDE8DF)
          .withValues(alpha: 0.55)
      ..strokeWidth = 0.5;

    // ========================================================
    // Vertical Lines
    // ========================================================

    for (
    double x = 0;
    x <= size.width;
    x += gridSize
    ) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(
          x,
          size.height,
        ),
        paint,
      );
    }

    // ========================================================
    // Horizontal Lines
    // ========================================================

    for (
    double y = 0;
    y <= size.height;
    y += gridSize
    ) {
      canvas.drawLine(
        Offset(0, y),
        Offset(
          size.width,
          y,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(
      covariant _GridPainter
      oldDelegate,
      ) {
    return oldDelegate.isDark !=
        isDark;
  }
}

// ============================================================
// Text Direction
// ============================================================

TextDirection _getTextDirection(
    BuildContext context,
    ) {
  final locale =
  Localizations.localeOf(context);

  if (locale.languageCode == 'ar') {
    return TextDirection.rtl;
  }

  return TextDirection.ltr;
}

// ============================================================
// Text Align
// ============================================================

TextAlign _getTextAlign(
    BuildContext context,
    ) {
  final locale =
  Localizations.localeOf(context);

  if (locale.languageCode == 'ar') {
    return TextAlign.right;
  }

  return TextAlign.left;
}