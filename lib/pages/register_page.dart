import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_translation.dart';
import '../services/api_service.dart';
import 'login_page.dart';
import 'user_info.dart';

/// ============================================================
/// FIT PRO - Register Page
/// ============================================================
/// شاشة إنشاء حساب جديد.
///
/// تدعم:
/// - Dark Mode / Light Mode
/// - العربية / الإنجليزية
/// - RTL / LTR
/// - التحقق من صحة البيانات
/// - إظهار وإخفاء كلمة المرور
///
/// بعد إنشاء الحساب:
/// Register → UserInfo → Dashboard
/// ============================================================

class RegisterPage extends StatefulWidget {
  // ==========================================================
  // Callbacks
  // ==========================================================

  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;

  const RegisterPage({
    super.key,
    this.onLocaleChanged,
    this.onThemeChanged,
  });

  // ==========================================================
  // Neon Green
  // ==========================================================

  static const Color neonGreen = Color(0xFF72FF00);

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

/// ============================================================
/// Register State
/// ============================================================

class _RegisterPageState extends State<RegisterPage> {
  // ==========================================================
  // Form
  // ==========================================================

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  // ==========================================================
  // Password Visibility
  // ==========================================================

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  // ==========================================================
  // Submission State
  // ==========================================================

  bool _isSubmitting = false;
  String? _errorMessage;

  // ==========================================================
  // Dispose
  // ==========================================================

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  // ==========================================================
  // Validators
  // ==========================================================

  String? _requiredValidator(String? value, AppLocalizations t) {
    if (value == null || value.trim().isEmpty) {
      return t.requiredField;
    }

    return null;
  }

  String? _emailValidator(String? value, AppLocalizations t) {
    final requiredError = _requiredValidator(value, t);

    if (requiredError != null) {
      return requiredError;
    }

    final email = value!.trim();

    final isValid = RegExp(
      r'^[\w.+-]+@[\w-]+\.[\w.-]+$',
    ).hasMatch(email);

    return isValid ? null : t.invalidEmail;
  }

  String? _phoneValidator(String? value, AppLocalizations t) {
    final requiredError = _requiredValidator(value, t);

    if (requiredError != null) {
      return requiredError;
    }

    final phone = value!.trim().replaceAll(' ', '');

    final isValid = RegExp(
      r'^\+?[0-9]{8,15}$',
    ).hasMatch(phone);

    return isValid ? null : t.invalidPhone;
  }

  String? _passwordValidator(String? value, AppLocalizations t) {
    final requiredError = _requiredValidator(value, t);

    if (requiredError != null) {
      return requiredError;
    }

    return value!.length >= 6 ? null : t.passwordTooShort;
  }

  String? _confirmPasswordValidator(String? value, AppLocalizations t) {
    final requiredError = _requiredValidator(value, t);

    if (requiredError != null) {
      return requiredError;
    }

    return value == _passwordController.text
        ? null
        : t.passwordsDoNotMatch;
  }

  // ==========================================================
  // Submit
  // ==========================================================

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();

    final result = await ApiService.signup(
      username: username,
      email: email,
      phone: phone,
      password: _passwordController.text,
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

    // ========================================================
    // REGISTER → USER INFO (ONBOARDING)
    // ========================================================

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => UserInfoPage(
          userId: data is Map ? data['user_id']?.toString() : null,
          fullName: username,
          email: email,
          phone: phone,
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
    );
  }

  // ==========================================================
  // Open Login
  // ==========================================================

  void _openLogin() {
    Navigator.pushAndRemoveUntil(
      context,

      MaterialPageRoute(
        builder: (_) => LoginPage(
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),

      (route) => route.isFirst,
    );
  }

  // ==========================================================
  // Build
  // ==========================================================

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
                physics: const BouncingScrollPhysics(),

                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    24,
                    14,
                    24,
                    28,
                  ),

                  child: Form(
                    key: _formKey,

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
                            alignment: Alignment.center,

                            children: [
                              // =================================================
                              // BACK BUTTON
                              // =================================================

                              Align(
                                alignment: Alignment.centerLeft,

                                child: SizedBox(
                                  width: 40,
                                  height: 40,

                                  child: IconButton(
                                    onPressed: () {
                                      Navigator.pop(context);
                                    },

                                    padding: EdgeInsets.zero,

                                    icon: const Icon(
                                      Icons.chevron_left,
                                      textDirection:
                                      TextDirection.ltr,
                                      size: 25,
                                    ),

                                    color: primaryTextColor,

                                    style: IconButton.styleFrom(
                                      backgroundColor: cardColor,

                                      side: BorderSide(
                                        color: borderColor,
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

                              // =================================================
                              // FIT PRO LOGO
                              // =================================================

                              _FitProLogo(
                                isDark: isDark,
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 34),

                        // ==================================================
                        // TITLE
                        // ==================================================

                        Text(
                          t.createAccountTitle,

                          textDirection:
                          _getTextDirection(context),

                          textAlign:
                          _getTextAlign(context),

                          style: TextStyle(
                            color: primaryTextColor,
                            fontSize: 32,
                            height: 1.05,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1.1,
                          ),
                        ),

                        const SizedBox(height: 12),

                        // ==================================================
                        // DESCRIPTION
                        // ==================================================

                        Text(
                          t.registerDescription,

                          textDirection:
                          _getTextDirection(context),

                          textAlign:
                          _getTextAlign(context),

                          style: TextStyle(
                            color: secondaryTextColor,
                            fontSize: 14,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                          ),
                        ),

                        const SizedBox(height: 28),

                        // ==================================================
                        // USERNAME
                        // ==================================================

                        _buildField(
                          title: t.username.toUpperCase(),
                          hint: t.enterUsername,
                          icon: Icons.person_outline,
                          controller: _usernameController,
                          validator: (value) =>
                              _requiredValidator(value, t),
                          cardColor: cardColor,
                          borderColor: borderColor,
                          primaryTextColor: primaryTextColor,
                          secondaryTextColor:
                          secondaryTextColor,
                        ),

                        const SizedBox(height: 17),

                        // ==================================================
                        // EMAIL
                        // ==================================================

                        _buildField(
                          title: t.email.toUpperCase(),
                          hint: t.enterEmail,
                          icon: Icons.mail_outline,
                          controller: _emailController,
                          keyboardType:
                          TextInputType.emailAddress,
                          validator: (value) =>
                              _emailValidator(value, t),
                          cardColor: cardColor,
                          borderColor: borderColor,
                          primaryTextColor: primaryTextColor,
                          secondaryTextColor:
                          secondaryTextColor,
                        ),

                        const SizedBox(height: 17),

                        // ==================================================
                        // PHONE
                        // ==================================================

                        _buildField(
                          title: t.phone.toUpperCase(),
                          hint: t.enterPhone,
                          icon: Icons.phone_outlined,
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9+]'),
                            ),
                          ],
                          validator: (value) =>
                              _phoneValidator(value, t),
                          cardColor: cardColor,
                          borderColor: borderColor,
                          primaryTextColor: primaryTextColor,
                          secondaryTextColor:
                          secondaryTextColor,
                        ),

                        const SizedBox(height: 17),

                        // ==================================================
                        // PASSWORD
                        // ==================================================

                        _buildField(
                          title: t.password.toUpperCase(),
                          hint: t.enterPassword,
                          icon: Icons.lock_outline,
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          validator: (value) =>
                              _passwordValidator(value, t),
                          cardColor: cardColor,
                          borderColor: borderColor,
                          primaryTextColor: primaryTextColor,
                          secondaryTextColor:
                          secondaryTextColor,
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() {
                                _obscurePassword =
                                !_obscurePassword;
                              });
                            },

                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons
                                  .visibility_off_outlined,

                              color: secondaryTextColor,

                              size: 20,
                            ),
                          ),
                        ),

                        const SizedBox(height: 17),

                        // ==================================================
                        // CONFIRM PASSWORD
                        // ==================================================

                        _buildField(
                          title:
                          t.confirmPassword.toUpperCase(),
                          hint: t.enterConfirmPassword,
                          icon: Icons.lock_reset_outlined,
                          controller:
                          _confirmPasswordController,
                          obscureText:
                          _obscureConfirmPassword,
                          textInputAction:
                          TextInputAction.done,
                          validator: (value) =>
                              _confirmPasswordValidator(
                                value,
                                t,
                              ),
                          cardColor: cardColor,
                          borderColor: borderColor,
                          primaryTextColor: primaryTextColor,
                          secondaryTextColor:
                          secondaryTextColor,
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() {
                                _obscureConfirmPassword =
                                !_obscureConfirmPassword;
                              });
                            },

                            icon: Icon(
                              _obscureConfirmPassword
                                  ? Icons.visibility_outlined
                                  : Icons
                                  .visibility_off_outlined,

                              color: secondaryTextColor,

                              size: 20,
                            ),
                          ),
                        ),

                        const SizedBox(height: 30),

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
                            margin: const EdgeInsets.only(bottom: 14),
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
                        // CREATE ACCOUNT BUTTON
                        // ==================================================

                        SizedBox(
                          width: double.infinity,
                          height: 58,

                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius:
                              BorderRadius.circular(18),

                              boxShadow: [
                                BoxShadow(
                                  color:
                                  RegisterPage.neonGreen
                                      .withValues(
                                    alpha: isDark
                                        ? 0.35
                                        : 0.20,
                                  ),

                                  blurRadius:
                                  isDark ? 25 : 15,

                                  spreadRadius: 2,

                                  offset: const Offset(0, 7),
                                ),
                              ],
                            ),

                            child: ElevatedButton(
                              onPressed:
                              _isSubmitting ? null : _submit,

                              style: ElevatedButton.styleFrom(
                                backgroundColor:
                                RegisterPage.neonGreen,

                                foregroundColor: Colors.black,

                                elevation: 0,

                                shape:
                                RoundedRectangleBorder(
                                  borderRadius:
                                  BorderRadius.circular(18),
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
                                MainAxisAlignment.center,

                                children: [
                                  Text(
                                    t.signUp.toUpperCase(),

                                    textDirection:
                                    _getTextDirection(
                                      context,
                                    ),

                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontSize: 14,
                                      fontWeight:
                                      FontWeight.w900,
                                      letterSpacing: 1.5,
                                    ),
                                  ),

                                  const SizedBox(width: 10),

                                  const Text(
                                    '→',

                                    style: TextStyle(
                                      color: Colors.black,
                                      fontSize: 23,
                                      height: 1,
                                      fontWeight:
                                      FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 26),

                        // ==================================================
                        // ALREADY HAVE ACCOUNT
                        // ==================================================

                        Center(
                          child: TextButton(
                            onPressed: _openLogin,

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
                                    t.alreadyHaveAccount,

                                    style: TextStyle(
                                      color:
                                      secondaryTextColor,
                                      fontSize: 12,
                                      fontWeight:
                                      FontWeight.w500,
                                    ),
                                  ),

                                  TextSpan(
                                    text: t.login,

                                    style: const TextStyle(
                                      color: RegisterPage
                                          .neonGreen,
                                      fontSize: 12,
                                      fontWeight:
                                      FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),

                              textDirection:
                              _getTextDirection(context),
                            ),
                          ),
                        ),

                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // Field
  // ==========================================================

  Widget _buildField({
    required String title,
    required String hint,
    required IconData icon,
    required TextEditingController controller,
    required String? Function(String?) validator,
    required Color cardColor,
    required Color borderColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    bool obscureText = false,
    TextInputAction textInputAction = TextInputAction.next,
    Widget? suffixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        _FieldTitle(text: title),

        const SizedBox(height: 9),

        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          obscureText: obscureText,
          textInputAction: textInputAction,
          cursorColor: RegisterPage.neonGreen,

          style: TextStyle(
            color: primaryTextColor,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),

          decoration: _inputDecoration(
            hintText: hint,
            icon: icon,
            cardColor: cardColor,
            borderColor: borderColor,
            secondaryTextColor: secondaryTextColor,
            suffixIcon: suffixIcon,
          ),

          validator: validator,
        ),
      ],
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

    contentPadding: const EdgeInsets.symmetric(
      horizontal: 16,
      vertical: 18,
    ),

    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(17),

      borderSide: BorderSide(
        color: borderColor,
        width: 1,
      ),
    ),

    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(17),

      borderSide: const BorderSide(
        color: RegisterPage.neonGreen,
        width: 1.2,
      ),
    ),

    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(17),

      borderSide: const BorderSide(
        color: Color(0xFFFF5252),
        width: 1,
      ),
    ),

    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(17),

      borderSide: const BorderSide(
        color: Color(0xFFFF5252),
        width: 1.2,
      ),
    ),
  );
}

// ============================================================
// Field Title
// ============================================================

class _FieldTitle extends StatelessWidget {
  final String text;

  const _FieldTitle({
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,

      textDirection: _getTextDirection(context),

      textAlign: _getTextAlign(context),

      style: const TextStyle(
        color: Color(0xFF4C9E00),
        fontSize: 12,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.8,
      ),
    );
  }
}

// ============================================================
// FIT PRO LOGO
// ============================================================

class _FitProLogo extends StatelessWidget {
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
                  : const Color(0xFF111111),

              fontSize: 18,
              fontWeight: FontWeight.w900,
              letterSpacing: 3.2,
            ),
          ),

          const TextSpan(
            text: 'PRO',

            style: TextStyle(
              color: RegisterPage.neonGreen,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              letterSpacing: 3.2,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Grid Background
// ============================================================

class _GridBackground extends StatelessWidget {
  final bool isDark;

  const _GridBackground({
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GridPainter(
        isDark: isDark,
      ),
    );
  }
}

// ============================================================
// Grid Painter
// ============================================================

class _GridPainter extends CustomPainter {
  final bool isDark;

  const _GridPainter({
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double gridSize = 32;

    final paint = Paint()
      ..color = isDark
          ? const Color(0xFF0D2118).withValues(alpha: 0.55)
          : const Color(0xFFDDE8DF).withValues(alpha: 0.55)
      ..strokeWidth = 0.5;

    // ========================================================
    // Vertical Lines
    // ========================================================

    for (double x = 0; x <= size.width; x += gridSize) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        paint,
      );
    }

    // ========================================================
    // Horizontal Lines
    // ========================================================

    for (double y = 0; y <= size.height; y += gridSize) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) {
    return oldDelegate.isDark != isDark;
  }
}

// ============================================================
// Text Direction
// ============================================================

TextDirection _getTextDirection(BuildContext context) {
  final locale = Localizations.localeOf(context);

  if (locale.languageCode == 'ar') {
    return TextDirection.rtl;
  }

  return TextDirection.ltr;
}

// ============================================================
// Text Align
// ============================================================

TextAlign _getTextAlign(BuildContext context) {
  final locale = Localizations.localeOf(context);

  if (locale.languageCode == 'ar') {
    return TextAlign.right;
  }

  return TextAlign.left;
}
