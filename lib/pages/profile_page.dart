import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/forma_bottom_nav.dart';
import 'login_page.dart';
import 'model_inputs_page.dart';
import 'user_info.dart';

/// Real profile surface: shows the signed-in user, edits body data and the
/// Home/Gym choice, and owns server/theme/language/sign-out settings.
class ProfilePage extends StatefulWidget {
  final ValueChanged<Locale>? onLocaleChanged;
  final VoidCallback? onThemeChanged;

  const ProfilePage({super.key, this.onLocaleChanged, this.onThemeChanged});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Map<String, String?> _session = const {};
  Map<String, dynamic>? _profile;
  String _location = 'gym';
  bool _loading = true;
  bool _savingLocation = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final session = await ApiService.session();
    var profile = await ApiService.cachedProfile();
    final userId = await ApiService.userId();
    if (userId != null) {
      // Refresh from the backend so edits made elsewhere show up here.
      final result = await ApiService.fetchProfile(userId);
      if (result.success && result.data is Map) {
        profile = Map<String, dynamic>.from(result.data as Map);
      }
    }
    final location = await ApiService.cachedTrainingLocation();
    if (!mounted) return;
    setState(() {
      _session = session;
      _profile = profile;
      _location = location;
      _loading = false;
    });
  }

  Future<void> _changeLocation(String location) async {
    if (_savingLocation || location == _location) return;
    setState(() {
      _savingLocation = true;
      _location = location;
    });
    await ApiService.saveTrainingLocation(location);

    // Persist the choice on the backend profile too when we have the data.
    final userId = await ApiService.userId();
    final profile = _profile;
    if (userId != null &&
        profile != null &&
        ApiService.profileHasMeasurements(profile)) {
      await ApiService.completeOnboarding(
        userId: userId,
        fullName: _displayName,
        age: (profile['age'] as num).round(),
        gender: profile['gender']?.toString() ?? 'Male',
        weightKg: (profile['weight_kg'] as num).toDouble(),
        heightCm: (profile['height_cm'] as num).toDouble(),
        goal: profile['goal']?.toString() ?? 'Build Muscle',
        activityLevel: profile['activity_level']?.toString() ?? 'active',
        trainingLocation: location,
        trainingDays: (profile['training_days'] as num?)?.round() ?? 4,
      );
    }
    if (!mounted) return;
    setState(() => _savingLocation = false);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          location == 'home'
              ? (isArabic
                    ? 'بقيت Home — تمارين الكاميرا AI متاحة في Train.'
                    : 'Switched to Home — AI camera training is in Train.')
              : (isArabic
                    ? 'بقيت Gym — جدول أسبوعي وفيديوهات، من غير كاميرا.'
                    : 'Switched to Gym — weekly schedule and videos, no camera.'),
        ),
      ),
    );
  }

  String get _displayName {
    final fromProfile = _profile?['full_name']?.toString().trim() ?? '';
    if (fromProfile.isNotEmpty) return fromProfile;
    final fromSession = _session['full_name']?.trim() ?? '';
    return fromSession.isEmpty ? 'Athlete' : fromSession;
  }

  Future<void> _signOut() async {
    await ApiService.clearSession();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => LoginPage(
          onLocaleChanged: widget.onLocaleChanged,
          onThemeChanged: widget.onThemeChanged,
        ),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final scheme = Theme.of(context).colorScheme;
    final profile = _profile;

    String value(String key, [String suffix = '']) {
      final raw = profile?[key];
      if (raw == null || raw.toString().trim().isEmpty) return '—';
      if (raw is num) {
        final text = raw == raw.roundToDouble()
            ? raw.round().toString()
            : raw.toStringAsFixed(1);
        return '$text$suffix';
      }
      return '${raw.toString()}$suffix';
    }

    return Scaffold(
      bottomNavigationBar: FormaBottomNavBar(
        currentIndex: FormaBottomNavBar.profileIndex,
        onLocaleChanged: widget.onLocaleChanged,
        onThemeChanged: widget.onThemeChanged,
      ),
      floatingActionButton: AiCoachFab(
        onLocaleChanged: widget.onLocaleChanged,
        onThemeChanged: widget.onThemeChanged,
      ),
      body: FormaBackground(
        child: SafeArea(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: FormaColors.primary),
                )
              : SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FormaPageHeader(
                        eyebrow: isArabic ? 'الحساب' : 'Account',
                        title: isArabic ? 'الملف الشخصي' : 'Profile',
                      ),
                      const SizedBox(height: 18),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          gradient: FormaColors.heroGradient,
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(color: FormaColors.darkBorder),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 62,
                              height: 62,
                              decoration: BoxDecoration(
                                gradient: FormaColors.primaryGradient,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Center(
                                child: Text(
                                  _displayName.isEmpty
                                      ? 'A'
                                      : _displayName[0].toUpperCase(),
                                  style: const TextStyle(
                                    color: FormaColors.onPrimary,
                                    fontSize: 26,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 23,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.4,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _session['email'] ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white60,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: FormaColors.primary.withValues(
                                        alpha: 0.16,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      _location == 'home'
                                          ? (isArabic
                                                ? 'تمرين منزلي • كاميرا AI'
                                                : 'HOME • AI CAMERA')
                                          : (isArabic
                                                ? 'تمرين جيم • جدول أسبوعي'
                                                : 'GYM • WEEKLY SCHEDULE'),
                                      style: const TextStyle(
                                        color: FormaColors.primary,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      FormaSectionTitle(
                        eyebrow: isArabic ? 'التدريب' : 'Training',
                        title: isArabic ? 'مكان التمرين' : 'Training location',
                        subtitle: isArabic
                            ? 'Home بيفتح كاميرا الـ AI، وGym بيوريك الجدول الأسبوعي والفيديوهات.'
                            : 'Home unlocks AI camera tracking; Gym shows the weekly schedule and videos.',
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _LocationCard(
                              selected: _location == 'home',
                              icon: Icons.videocam_rounded,
                              title: isArabic ? 'منزل' : 'Home',
                              subtitle: isArabic ? 'كاميرا AI' : 'AI camera',
                              onTap: _savingLocation
                                  ? null
                                  : () => _changeLocation('home'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _LocationCard(
                              selected: _location == 'gym',
                              icon: Icons.calendar_month_rounded,
                              title: isArabic ? 'جيم' : 'Gym',
                              subtitle: isArabic
                                  ? 'جدول أسبوعي'
                                  : 'Weekly schedule',
                              onTap: _savingLocation
                                  ? null
                                  : () => _changeLocation('gym'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      FormaSectionTitle(
                        eyebrow: isArabic ? 'القياسات' : 'Measurements',
                        title: isArabic ? 'بيانات الجسم' : 'Body data',
                        subtitle: profile == null
                            ? (isArabic
                                  ? 'لسه مفيش بيانات محفوظة — كمّل الإعداد عشان الخطة تتبني على قياساتك.'
                                  : 'No saved measurements yet — finish setup so the plan uses your real numbers.')
                            : null,
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 14,
                            children: [
                              _Stat(
                                label: isArabic ? 'العمر' : 'Age',
                                value: value('age'),
                              ),
                              _Stat(
                                label: isArabic ? 'الوزن' : 'Weight',
                                value: value('weight_kg', ' kg'),
                              ),
                              _Stat(
                                label: isArabic ? 'الطول' : 'Height',
                                value: value('height_cm', ' cm'),
                              ),
                              _Stat(
                                label: isArabic ? 'الجنس' : 'Gender',
                                value: value('gender'),
                              ),
                              _Stat(
                                label: isArabic ? 'الهدف' : 'Goal',
                                value: value('goal'),
                              ),
                              _Stat(
                                label: isArabic ? 'أيام/أسبوع' : 'Days/week',
                                value: value('training_days'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () async {
                          final userId = await ApiService.userId();
                          if (!context.mounted) return;
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => UserInfoPage(
                                userId: userId,
                                fullName: _displayName,
                                onLocaleChanged: widget.onLocaleChanged,
                                onThemeChanged: widget.onThemeChanged,
                              ),
                            ),
                          );
                          _load();
                        },
                        icon: const Icon(Icons.monitor_weight_outlined),
                        label: Text(
                          isArabic ? 'تعديل بيانات الجسم' : 'Edit body data',
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final userId = await ApiService.userId();
                          if (!context.mounted) return;
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ModelInputsPage(
                                userId: userId,
                                fullName: _displayName,
                                onLocaleChanged: widget.onLocaleChanged,
                                onThemeChanged: widget.onThemeChanged,
                              ),
                            ),
                          );
                          _load();
                        },
                        icon: const Icon(Icons.tune_rounded),
                        label: Text(
                          isArabic
                              ? 'إعدادات الخطة والمكان'
                              : 'Plan inputs & location',
                        ),
                      ),
                      const SizedBox(height: 24),
                      FormaSectionTitle(
                        eyebrow: isArabic ? 'التطبيق' : 'App',
                        title: isArabic ? 'الإعدادات' : 'Settings',
                      ),
                      const SizedBox(height: 8),
                      Card(
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(
                                Icons.dns_outlined,
                                color: FormaColors.accent,
                              ),
                              title: Text(
                                isArabic ? 'رابط السيرفر' : 'Server URL',
                                style: TextStyle(color: scheme.onSurface),
                              ),
                              subtitle: Text(
                                ApiService.baseUrl,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () async {
                                await ApiService.showServerSettingsDialog(
                                  context,
                                );
                                if (mounted) setState(() {});
                              },
                            ),
                            const Divider(height: 1),
                            if (widget.onThemeChanged != null)
                              ListTile(
                                leading: Icon(
                                  isDark
                                      ? Icons.light_mode_outlined
                                      : Icons.dark_mode_outlined,
                                  color: FormaColors.accent,
                                ),
                                title: Text(
                                  isArabic ? 'تغيير المظهر' : 'Toggle theme',
                                  style: TextStyle(color: scheme.onSurface),
                                ),
                                onTap: widget.onThemeChanged,
                              ),
                            if (widget.onLocaleChanged != null) ...[
                              const Divider(height: 1),
                              ListTile(
                                leading: const Icon(
                                  Icons.language_rounded,
                                  color: FormaColors.accent,
                                ),
                                title: Text(
                                  isArabic
                                      ? 'Switch to English'
                                      : 'التبديل للعربية',
                                  style: TextStyle(color: scheme.onSurface),
                                ),
                                onTap: () => widget.onLocaleChanged!.call(
                                  Locale(isArabic ? 'en' : 'ar'),
                                ),
                              ),
                            ],
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(
                                Icons.logout_rounded,
                                color: FormaColors.danger,
                              ),
                              title: Text(
                                isArabic ? 'تسجيل الخروج' : 'Sign out',
                                style: const TextStyle(
                                  color: FormaColors.danger,
                                ),
                              ),
                              subtitle: Text(
                                isArabic
                                    ? 'بيتمسح البروفايل والخطة والمكان ونتائج الكاميرا من الجهاز.'
                                    : 'Clears profile, plan, location and camera results from this device.',
                              ),
                              onTap: _signOut,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;

  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 96,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: scheme.onSurface.withValues(alpha: 0.55),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Home/Gym choice card on Profile — same language as Dashboard modes.
class _LocationCard extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _LocationCard({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(FormaRadii.card),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected
                ? (isDark
                      ? FormaColors.darkSurfaceRaised
                      : const Color(0xFFEFF6E3))
                : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(FormaRadii.card),
            border: Border.all(
              color: selected ? FormaColors.primary : theme.colorScheme.outline,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  FormaIconBadge(
                    icon: icon,
                    color: selected
                        ? (isDark
                              ? FormaColors.primary
                              : FormaColors.primaryDark)
                        : null,
                    size: 40,
                  ),
                  const Spacer(),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    color: selected
                        ? (isDark
                              ? FormaColors.primary
                              : FormaColors.primaryDark)
                        : theme.colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(title, style: theme.textTheme.titleLarge),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
