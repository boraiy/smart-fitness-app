import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';
import 'youtube_embed_view.dart';

/// Extracts the 11-character YouTube video ID from `watch?v=`, `youtu.be/`,
/// `shorts/`, or `embed/` URLs.
String? extractYouTubeVideoId(String? url) {
  if (url == null) return null;
  final trimmed = url.trim();
  if (trimmed.isEmpty) return null;

  final uri = Uri.tryParse(trimmed);
  if (uri == null) return null;

  if (uri.host.contains('youtu.be') && uri.pathSegments.isNotEmpty) {
    return _validYouTubeId(uri.pathSegments.first);
  }

  final v = uri.queryParameters['v'];
  if (v != null) {
    final valid = _validYouTubeId(v);
    if (valid != null) return valid;
  }

  for (var i = 0; i < uri.pathSegments.length; i++) {
    final seg = uri.pathSegments[i];
    if ((seg == 'embed' || seg == 'shorts') &&
        i + 1 < uri.pathSegments.length) {
      return _validYouTubeId(uri.pathSegments[i + 1]);
    }
  }

  return _validYouTubeId(trimmed);
}

String? _validYouTubeId(String raw) {
  final clean = raw.trim();
  final match = RegExp(r'^[a-zA-Z0-9_-]{11}$').firstMatch(clean);
  return match?.group(0);
}

/// Returns the high-quality thumbnail URL for a YouTube video, or `null`.
String? youtubeThumbnailUrl(String? videoUrl) {
  final id = extractYouTubeVideoId(videoUrl);
  if (id == null) return null;
  return 'https://img.youtube.com/vi/$id/hqdefault.jpg';
}

/// Shows an in-app YouTube tutorial dialog before starting an exercise.
///
/// Returns `true` if the user chooses to proceed to AI Camera workout tracking,
/// or `false` / `null` if dismissed.
Future<bool?> showExerciseVideoDialog(
  BuildContext context, {
  required String exerciseName,
  required String setsLabel,
  required String videoUrl,
  required bool isArabic,
  required bool isHomeMode,
  bool showStartCameraButton = true,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _ExerciseVideoDialog(
      exerciseName: exerciseName,
      setsLabel: setsLabel,
      videoUrl: videoUrl,
      isArabic: isArabic,
      isHomeMode: isHomeMode,
      showStartCameraButton: showStartCameraButton,
    ),
  );
}

class _ExerciseVideoDialog extends StatelessWidget {
  final String exerciseName;
  final String setsLabel;
  final String videoUrl;
  final bool isArabic;
  final bool isHomeMode;
  final bool showStartCameraButton;

  const _ExerciseVideoDialog({
    required this.exerciseName,
    required this.setsLabel,
    required this.videoUrl,
    required this.isArabic,
    required this.isHomeMode,
    required this.showStartCameraButton,
  });

  Future<void> _openInYouTube(BuildContext context) async {
    final uri = Uri.tryParse(videoUrl);
    if (uri == null) return;
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'تعذر فتح تطبيق يوتيوب. انسخ الرابط: $videoUrl'
                : 'Could not launch YouTube externally.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const neonGreen = FormaColors.primary;
    final videoId = extractYouTubeVideoId(videoUrl);
    final bgColor = isDark ? const Color(0xFF0E1728) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0C1A2E);
    final mutedColor = isDark ? Colors.white70 : const Color(0xFF5B6B82);

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Dialog(
        backgroundColor: bgColor,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(color: Theme.of(context).colorScheme.outline),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: neonGreen.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: neonGreen.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isHomeMode
                                ? Icons.videocam_rounded
                                : Icons.calendar_month_rounded,
                            size: 14,
                            color: isDark ? neonGreen : const Color(0xFF5C8A12),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isArabic
                                ? (isHomeMode ? 'تمرين منزلي' : 'تمرين جيم')
                                : (isHomeMode ? 'HOME WORKOUT' : 'GYM WORKOUT'),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? neonGreen
                                  : const Color(0xFF5C8A12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: Icon(Icons.close, color: mutedColor),
                      tooltip: isArabic ? 'إغلاق' : 'Close',
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  exerciseName,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                if (setsLabel.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    setsLabel,
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (videoId != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: YouTubeEmbedView(videoId: videoId),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF142036)
                          : const Color(0xFFF4F7FA),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      isArabic
                          ? 'مفيش فيديو موثق للتمرين ده لسه — مش هنعرض فيديو تمرين تاني مكانه.'
                          : 'No verified tutorial video for this exercise yet — we will not show a different exercise instead.',
                      style: TextStyle(color: mutedColor, height: 1.4),
                    ),
                  ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF142036)
                        : const Color(0xFFF4F7FA),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.ondemand_video_rounded,
                        size: 18,
                        color: FormaColors.accent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isHomeMode
                              ? (isArabic
                                    ? 'شاهد طريقة الأداء الصحيحة قبل بدء التمرين بالكاميرا الذكية.'
                                    : 'Watch the proper technique before starting AI camera tracking.')
                              : (isArabic
                                    ? 'شاهد طريقة الأداء الصحيحة، وبعدين نفّذ في الجيم.'
                                    : 'Watch the proper technique, then perform it in the gym.'),
                          style: TextStyle(
                            color: mutedColor,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (showStartCameraButton) ...[
                  ElevatedButton.icon(
                    onPressed: () => Navigator.of(context).pop(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: neonGreen,
                      foregroundColor: FormaColors.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.videocam_rounded),
                    label: Text(
                      isArabic
                          ? 'ابدأ التمرين (الكاميرا الذكية)'
                          : 'Start Workout (AI Camera)',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: videoId == null
                            ? null
                            : () => _openInYouTube(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: textColor,
                          side: BorderSide(
                            color: mutedColor.withValues(alpha: 0.35),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: Text(
                          isArabic ? 'فتح في يوتيوب' : 'Open on YouTube',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        style: TextButton.styleFrom(
                          foregroundColor: mutedColor,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: Text(
                          isArabic ? 'رجوع' : 'Back',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
