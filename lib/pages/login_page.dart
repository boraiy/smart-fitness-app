import 'package:flutter/material.dart';

import '../app_translation.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'dashboard_page.dart';
import 'register_page.dart';
import 'user_info.dart';

/// Sign-in. One calm card on the navy backdrop: brand, welcome, email,
/// password, a single primary action, and a clear inline error when the
/// backend rejects the attempt. No duplicated fields, no dead buttons.
class LoginPage extends StatefulWidget {
  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;

  const LoginPage({super.key, this.onLocaleChanged, this.onThemeChanged});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = _isArabic
            ? 'اكتب البريد الإلكتروني وكلمة المرور عشان تكمل.'
            : 'Enter your email and password to continue.';
      });
      return;
    }
    if (!RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$').hasMatch(email)) {
      setState(() {
        _errorMessage = _isArabic
            ? 'البريد الإلكتروني مش مكتوب بصيغة صحيحة.'
            : 'That email address does not look valid.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final result = await ApiService.login(email: email, password: password);
    if (!mounted) return;

    if (!result.success) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = result.message;
      });
      return;
    }

    final data = result.data;
    if (data is! Map) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = _isArabic
            ? 'السيرفر رجّع رد غير متوقع. حاول تاني.'
            : 'The server returned an unexpected sign-in response. Try again.';
      });
      return;
    }
    await ApiService.saveSession(Map<String, dynamic>.from(data));
    if (!mounted) return;

    final userId = await ApiService.userId();
    if (userId == null || await ApiService.accessToken() == null) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = _isArabic
            ? 'تسجيل الدخول ما رجّعش جلسة. أكّد بريدك الإلكتروني وبعدين حاول تاني.'
            : 'Sign-in did not return a session. Confirm your email, then try again.';
      });
      return;
    }

    // Fetch the real profile before routing: a returning user lands on
    // their own dashboard, a new user goes through onboarding.
    final profileResult = await ApiService.fetchProfile(userId);
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    final bool needsOnboarding;
    if (profileResult.success && profileResult.data is Map) {
      needsOnboarding = !ApiService.profileHasMeasurements(
        Map<String, dynamic>.from(profileResult.data as Map),
      );
    } else {
      needsOnboarding = await ApiService.needsOnboarding();
    }
    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => needsOnboarding
            ? UserInfoPage(
                userId: userId,
                fullName: data['full_name']?.toString(),
                email: email,
                onLocaleChanged: widget.onLocaleChanged,
                onThemeChanged: widget.onThemeChanged,
              )
            : DashboardPage(
                onLocaleChanged: widget.onLocaleChanged,
                onThemeChanged: widget.onThemeChanged,
              ),
      ),
      (route) => false,
    );
  }

  void _forgotPassword() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isArabic
              ? 'استعادة كلمة المرور مش متاحة حالياً — تواصل مع إدارة المشروع.'
              : 'Password reset is not available yet — contact the project admin.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: FormaBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        FormaGhostIconButton(
                          icon: Icons.arrow_back_rounded,
                          tooltip: _isArabic ? 'رجوع' : 'Back',
                          onPressed: () => Navigator.maybePop(context),
                        ),
                        const Spacer(),
                        FormaLogoMark(
                          size: 38,
                          showWordmark: true,
                          onDark: isDark,
                        ),
                        const Spacer(),
                        FormaGhostIconButton(
                          icon: Icons.dns_outlined,
                          tooltip: _isArabic
                              ? 'رابط السيرفر'
                              : 'Backend server',
                          onPressed: () =>
                              ApiService.showServerSettingsDialog(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 44),
                    FormaEyebrow(_isArabic ? 'تسجيل الدخول' : 'Sign in'),
                    const SizedBox(height: 10),
                    Text(t.welcomeBack, style: theme.textTheme.displaySmall),
                    const SizedBox(height: 10),
                    Text(
                      t.loginDescription,
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 14.5,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 28),
                    FormaCard(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _FieldLabel(t.email),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            cursorColor: FormaColors.accent,
                            decoration: InputDecoration(
                              hintText: t.enterEmail,
                              prefixIcon: const Icon(
                                Icons.mail_outline_rounded,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          _FieldLabel(t.password),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.password],
                            cursorColor: FormaColors.accent,
                            onSubmitted: (_) => _signIn(),
                            decoration: InputDecoration(
                              hintText: t.enterPassword,
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                              ),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton(
                              onPressed: _forgotPassword,
                              child: Text(t.forgotPassword),
                            ),
                          ),
                          if (_errorMessage != null) ...[
                            FormaErrorBanner(message: _errorMessage!),
                            const SizedBox(height: 16),
                          ],
                          FormaPrimaryButton(
                            label: t.login,
                            icon: Icons.login_rounded,
                            loading: _isSubmitting,
                            onPressed: _signIn,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Center(
                      child: TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => RegisterPage(
                                onLocaleChanged: widget.onLocaleChanged,
                                onThemeChanged: widget.onThemeChanged,
                              ),
                            ),
                          );
                        },
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${t.dontHaveAccount} ',
                                style: TextStyle(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              TextSpan(
                                text: t.signUp,
                                style: TextStyle(
                                  color: isDark
                                      ? FormaColors.primary
                                      : FormaColors.primaryDark,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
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

class _FieldLabel extends StatelessWidget {
  final String text;

  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}
