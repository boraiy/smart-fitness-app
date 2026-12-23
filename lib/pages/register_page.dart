import 'package:flutter/material.dart';

import '../app_translation.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'login_page.dart';
import 'user_info.dart';

/// Create account. Same calm card language as sign-in: brand, title,
/// five clearly labelled fields with inline validation, one primary
/// action, and a readable error banner for backend failures.
class RegisterPage extends StatefulWidget {
  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;

  const RegisterPage({super.key, this.onLocaleChanged, this.onThemeChanged});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? _requiredValidator(String? value, AppLocalizations t) =>
      (value == null || value.trim().isEmpty) ? t.requiredField : null;

  String? _emailValidator(String? value, AppLocalizations t) {
    final requiredError = _requiredValidator(value, t);
    if (requiredError != null) return requiredError;
    final isValid = RegExp(
      r'^[\w.+-]+@[\w-]+\.[\w.-]+$',
    ).hasMatch(value!.trim());
    return isValid ? null : t.invalidEmail;
  }

  String? _phoneValidator(String? value, AppLocalizations t) {
    final requiredError = _requiredValidator(value, t);
    if (requiredError != null) return requiredError;
    final phone = value!.trim().replaceAll(' ', '');
    return RegExp(r'^\+?[0-9]{8,15}$').hasMatch(phone) ? null : t.invalidPhone;
  }

  String? _passwordValidator(String? value, AppLocalizations t) {
    final requiredError = _requiredValidator(value, t);
    if (requiredError != null) return requiredError;
    return value!.length >= 6 ? null : t.passwordTooShort;
  }

  String? _confirmPasswordValidator(String? value, AppLocalizations t) {
    final requiredError = _requiredValidator(value, t);
    if (requiredError != null) return requiredError;
    return value == _passwordController.text ? null : t.passwordsDoNotMatch;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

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
      return;
    }

    final data = result.data;
    if (data is Map) {
      await ApiService.saveSession(Map<String, dynamic>.from(data));
      await ApiService.saveFullName(username);
    }
    if (!mounted) return;

    final userId = await ApiService.userId();
    final token = await ApiService.accessToken();
    if (userId == null || token == null) {
      // Email confirmation is enabled on the backend: no session yet.
      final message = _isArabic
          ? 'تم إنشاء الحساب. أكّد بريدك الإلكتروني وبعدين سجّل دخول.'
          : 'Account created. Confirm your email, then sign in.';
      setState(() {
        _isSubmitting = false;
        _errorMessage = message;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      _openLogin();
      return;
    }

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => UserInfoPage(
          userId: userId,
          fullName: username,
          email: email,
          phone: phone,
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
      (route) => false,
    );
  }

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
                child: Form(
                  key: _formKey,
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
                      const SizedBox(height: 36),
                      FormaEyebrow(_isArabic ? 'حساب جديد' : 'New account'),
                      const SizedBox(height: 10),
                      Text(
                        t.createAccountTitle,
                        style: theme.textTheme.displaySmall,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        t.registerDescription,
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 14.5,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 26),
                      FormaCard(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _field(
                              label: t.username,
                              controller: _usernameController,
                              hint: t.enterUsername,
                              icon: Icons.person_outline_rounded,
                              validator: (v) => _requiredValidator(v, t),
                              autofillHints: const [AutofillHints.name],
                            ),
                            _field(
                              label: t.email,
                              controller: _emailController,
                              hint: t.enterEmail,
                              icon: Icons.mail_outline_rounded,
                              keyboardType: TextInputType.emailAddress,
                              validator: (v) => _emailValidator(v, t),
                              autofillHints: const [AutofillHints.email],
                            ),
                            _field(
                              label: t.phone,
                              controller: _phoneController,
                              hint: t.enterPhone,
                              icon: Icons.phone_outlined,
                              keyboardType: TextInputType.phone,
                              validator: (v) => _phoneValidator(v, t),
                              autofillHints: const [
                                AutofillHints.telephoneNumber,
                              ],
                            ),
                            _field(
                              label: t.password,
                              controller: _passwordController,
                              hint: t.enterPassword,
                              icon: Icons.lock_outline_rounded,
                              obscureText: _obscurePassword,
                              validator: (v) => _passwordValidator(v, t),
                              autofillHints: const [AutofillHints.newPassword],
                              suffixIcon: _visibilityToggle(
                                _obscurePassword,
                                () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                            ),
                            _field(
                              label: t.confirmPassword,
                              controller: _confirmPasswordController,
                              hint: t.enterConfirmPassword,
                              icon: Icons.lock_reset_outlined,
                              obscureText: _obscureConfirmPassword,
                              validator: (v) => _confirmPasswordValidator(v, t),
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _submit(),
                              suffixIcon: _visibilityToggle(
                                _obscureConfirmPassword,
                                () => setState(
                                  () => _obscureConfirmPassword =
                                      !_obscureConfirmPassword,
                                ),
                              ),
                              last: true,
                            ),
                            if (_errorMessage != null) ...[
                              const SizedBox(height: 6),
                              FormaErrorBanner(message: _errorMessage!),
                              const SizedBox(height: 16),
                            ] else
                              const SizedBox(height: 8),
                            FormaPrimaryButton(
                              label: t.createAccountTitle,
                              icon: Icons.person_add_alt_1_rounded,
                              loading: _isSubmitting,
                              onPressed: _submit,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Center(
                        child: TextButton(
                          onPressed: _openLogin,
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '${t.alreadyHaveAccount} ',
                                  style: TextStyle(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                TextSpan(
                                  text: t.signIn,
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
      ),
    );
  }

  Widget _visibilityToggle(bool obscured, VoidCallback onPressed) {
    return IconButton(
      onPressed: onPressed,
      icon: Icon(
        obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        size: 20,
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required String? Function(String?) validator,
    TextInputType? keyboardType,
    bool obscureText = false,
    Widget? suffixIcon,
    List<String>? autofillHints,
    TextInputAction textInputAction = TextInputAction.next,
    ValueChanged<String>? onFieldSubmitted,
    bool last = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            obscureText: obscureText,
            validator: validator,
            autofillHints: autofillHints,
            textInputAction: textInputAction,
            onFieldSubmitted: onFieldSubmitted,
            cursorColor: FormaColors.accent,
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: Icon(icon),
              suffixIcon: suffixIcon,
            ),
          ),
        ],
      ),
    );
  }
}
