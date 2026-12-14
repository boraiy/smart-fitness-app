import 'dart:async';

import 'package:flutter/material.dart';

import '../services/api_service.dart';

/// ============================================================
/// FIT PRO - AI Coach Page
/// ============================================================
/// صفحة الـ AI Coach / AI Chatbot.
///
/// حاليًا:
/// - تصميم Chat UI
/// - رسائل المستخدم والـ AI
/// - Input لإرسال الرسائل
/// - رد تجريبي تلقائي
///
/// لاحقًا:
/// - توصيل الصفحة بـ AI API حقيقي.
/// ============================================================

class AICoachPage extends StatefulWidget {
  const AICoachPage({super.key});

  @override
  State<AICoachPage> createState() => _AICoachPageState();
}

/// ============================================================
/// AI Coach State
/// ============================================================

class _AICoachPageState extends State<AICoachPage> {
  // ==========================================================
  // Controllers
  // ==========================================================

  final TextEditingController _messageController =
  TextEditingController();

  final ScrollController _scrollController =
  ScrollController();

  // ==========================================================
  // Messages & Session
  // ==========================================================

  final List<_ChatMessage> _messages = <_ChatMessage>[];
  String _userName = '';
  String? _sessionId;
  bool _isTyping = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initWelcome());
  }

  Future<void> _initWelcome() async {
    final name = await ApiService.fullName();
    if (!mounted) return;
    _userName = (name ?? '').trim();
    if (_messages.isEmpty) {
      setState(() {
        _messages.add(
          _ChatMessage(
            text: _welcomeText(isReset: false),
            isUser: false,
            time: _currentTime(),
          ),
        );
      });
    }
  }

  String _welcomeText({required bool isReset}) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final displayName = _userName.isEmpty || _userName == 'Guest Athlete'
        ? (isArabic ? 'يا بطل' : 'champ')
        : _userName;

    if (isArabic) {
      return isReset
          ? "أهلاً $displayName! 👋 تم بدء محادثة جديدة. اسألني عن سعراتك، جدولك، بدائل الأكل، أو تصحيح أي تمرين! 💪"
          : "أهلاً $displayName! 👋 أنا مدربك الذكي في **Fit Pro**.\nاسألني عن سعراتك والماكروز، الأكلات المصرية وبدائلها، تمارين الجيم والمنزل، أو تصحيح التكنيك!";
    }
    return isReset
        ? "Hey $displayName! 👋 Fresh session started. How can I help you train or eat better today?"
        : "Hey $displayName! 👋 I'm your **Fit Pro AI Coach**.\nAsk me about your daily calories & macros, Egyptian food swaps, gym/home workouts, or exercise form fixes!";
  }

  // ==========================================================
  // Send Message
  // ==========================================================

  void _sendMessage() {
    final text = _messageController.text.trim();

    if (text.isEmpty) return;

    setState(() {
      _messages.add(
        _ChatMessage(
          text: text,
          isUser: true,
          time: _currentTime(),
        ),
      );

      _messageController.clear();
    });

    _scrollToBottom();

    _replyTo(text);
  }

  void _onSuggestionTap(String text) {
    _messageController.text = text;
    _sendMessage();
  }

  void _clearChat() {
    final oldSession = _sessionId;
    if (oldSession != null && oldSession.isNotEmpty) {
      unawaited(ApiService.clearChatSession(oldSession));
    }
    setState(() {
      _sessionId = null;
      _messages.clear();
      _messages.add(
        _ChatMessage(
          text: _welcomeText(isReset: true),
          isUser: false,
          time: _currentTime(),
        ),
      );
    });
  }

  // ==========================================================
  // Backend Reply
  // ==========================================================

  Future<void> _replyTo(String text) async {
    setState(() => _isTyping = true);
    _scrollToBottom();

    final userId = await ApiService.userId();
    final profile = await ApiService.cachedProfile();
    final result = await ApiService.chat(
      text,
      sessionId: _sessionId,
      userId: userId,
      userProfile: profile,
    );

    if (!mounted) return;

    setState(() => _isTyping = false);

    String reply;
    if (result.success) {
      final data = result.data;
      if (data is Map) {
        reply = data['response']?.toString() ??
            'Got it! Keep training consistently and progressively overload.';
        if (data['session_id'] != null) {
          _sessionId = data['session_id'].toString();
        }
      } else {
        reply = data?.toString() ??
            'Got it! Keep training consistently and progressively overload.';
      }
    } else {
      reply = _getOfflineFallback(text);
    }

    setState(() {
      _messages.add(
        _ChatMessage(
          text: reply,
          isUser: false,
          time: _currentTime(),
        ),
      );
    });

    _scrollToBottom();
  }

  String _getOfflineFallback(String text) {
    final q = text.toLowerCase();
    final serverHint = "\n\n⚠️ *(Offline mode — tap the server icon above to verify backend URL: ${ApiService.baseUrl})*";
    if (q.contains('سعر') || q.contains('calorie') || q.contains('احسب') || q.contains('وزن') || q.contains('سعرات')) {
      return "🎯 **حساب السعرات والماكروز بدقة:**\n"
          "وفقاً لمعادلة Mifflin-St Jeor، يتم حساب السعرات بناءً على العمر، الطول، الوزن، ومستوى النشاط.\n"
          "مثال لوزن 75 كجم وهدف التضخيم: تحتاج تقريباً 2400-2600 سعرة حرارية مع 150 جرام بروتين يومياً. 💪$serverHint";
    }
    if (q.contains('تمرين') || q.contains('عضلة') || q.contains('صدر') || q.contains('ظهر') || q.contains('باي') || q.contains('تراي') || q.contains('سكوات') || q.contains('workout') || q.contains('chest') || q.contains('squat')) {
      return "🏋️ **إرشادات التدريب الفعّال:**\n"
          "- احرص على الإحماء الجيد لمدة 5-10 دقائق.\n"
          "- طبق مبدأ التحكم بالحركة (Eccentric phase) وابتعد عن التسرع.\n"
          "- التزم بمبدأ الحمل الزائد التدريجي (Progressive Overload) لضمان النمو العضلي المستمر. 🔥$serverHint";
    }
    if (q.contains('اكل') || q.contains('طعام') || q.contains('بروتين') || q.contains('بديل') || q.contains('فراخ') || q.contains('بيض') || q.contains('شوفان') || q.contains('food') || q.contains('alternative')) {
      return "🥗 **التغذية والمصادر المعتمدة:**\n"
          "- **البروتين:** صدور الدجاج (31 جم بروتين لكل 100 جم)، البيض، والجبن القريش.\n"
          "- **الكاربوهيدرات:** الشوفان، الأرز، والبطاطس.\n"
          "- احرص على شرب 3-4 لتر ماء يومياً وتوزيع وجباتك على 4-5 مرات.$serverHint";
    }
    return "أهلاً بك يا بطل! 🌟 السيرفر غير متصل حالياً على `${ApiService.baseUrl}`.\nتأكد من تشغيل الباك إند أو اضغط أيقونة السيرفر بالأعلى لتحديث عنوان الـ IP.$serverHint";
  }

  // ==========================================================
  // Current Time
  // ==========================================================

  String _currentTime() {
    final now = TimeOfDay.now();

    final hour = now.hourOfPeriod == 0
        ? 12
        : now.hourOfPeriod;

    final minute =
    now.minute.toString().padLeft(2, '0');

    final period =
    now.period == DayPeriod.am ? 'AM' : 'PM';

    return '$hour:$minute $period';
  }

  // ==========================================================
  // Scroll To Bottom
  // ==========================================================

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback(
          (_) {
        if (!_scrollController.hasClients) return;

        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration:
          const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      },
    );
  }

  // ==========================================================
  // Dispose
  // ==========================================================

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();

    super.dispose();
  }

  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    // ========================================================
    // Theme
    // ========================================================

    final isDark =
        Theme.of(context).brightness ==
            Brightness.dark;
    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';

    // ========================================================
    // Colors
    // ========================================================

    final backgroundColor = isDark
        ? const Color(0xFF080908)
        : const Color(0xFFF5F8F5);

    final cardColor = isDark
        ? const Color(0xFF191A19)
        : Colors.white;

    final primaryTextColor = isDark
        ? Colors.white
        : const Color(0xFF111111);

    final secondaryTextColor = isDark
        ? Colors.white54
        : const Color(0xFF627064);

    final borderColor = isDark
        ? const Color(0xFF292A29)
        : const Color(0xFFDCE5DD);

    return Scaffold(
      backgroundColor: backgroundColor,

      // ======================================================
      // BODY
      // ======================================================

      body: SafeArea(
        child: Column(
          children: [
            // ==================================================
            // HEADER
            // ==================================================

            _AIHeader(
              isDark: isDark,
              isArabic: isArabic,
              cardColor: cardColor,
              primaryTextColor:
              primaryTextColor,
              secondaryTextColor:
              secondaryTextColor,
              borderColor: borderColor,
              onClear: _clearChat,
              onServerSettings: () => ApiService.showServerSettingsDialog(context),
            ),

            // ==================================================
            // CHAT
            // ==================================================

            Expanded(
              child: ListView.builder(
                controller: _scrollController,

                physics:
                const BouncingScrollPhysics(),

                padding:
                const EdgeInsets.fromLTRB(
                  20,
                  18,
                  20,
                  18,
                ),

                itemCount: _messages.length + (_isTyping ? 1 : 0),

                itemBuilder:
                    (context, index) {
                  if (index == _messages.length) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: const Color(0xFF72FF00),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Center(
                              child: Text(
                                '🤖',
                                style: TextStyle(fontSize: 17),
                              ),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFF72FF00),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  isArabic
                                      ? 'المدرب الذكي يكتب...'
                                      : 'AI Coach is thinking...',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: secondaryTextColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  final message =
                  _messages[index];

                  return _ChatBubble(
                    message: message,
                    isDark: isDark,
                    cardColor: cardColor,
                    primaryTextColor:
                    primaryTextColor,
                    secondaryTextColor:
                    secondaryTextColor,
                  );
                },
              ),
            ),

            // ==================================================
            // SUGGESTION CHIPS
            // ==================================================

            _SuggestionChips(onSelected: _onSuggestionTap),

            const SizedBox(height: 8),

            // ==================================================
            // MESSAGE INPUT
            // ==================================================

            _MessageInput(
              controller:
              _messageController,
              isDark: isDark,
              isArabic: isArabic,
              cardColor: cardColor,
              borderColor: borderColor,
              primaryTextColor:
              primaryTextColor,
              secondaryTextColor:
              secondaryTextColor,
              onSend: _sendMessage,
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// AI Header
// ============================================================

class _AIHeader extends StatelessWidget {
  final bool isDark;
  final bool isArabic;
  final Color cardColor;
  final Color primaryTextColor;
  final Color secondaryTextColor;
  final Color borderColor;
  final VoidCallback onClear;
  final VoidCallback onServerSettings;

  const _AIHeader({
    required this.isDark,
    required this.isArabic,
    required this.cardColor,
    required this.primaryTextColor,
    required this.secondaryTextColor,
    required this.borderColor,
    required this.onClear,
    required this.onServerSettings,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,

      padding:
      const EdgeInsets.fromLTRB(
        14,
        12,
        20,
        12,
      ),

      decoration: BoxDecoration(
        color: cardColor,

        border: Border(
          bottom: BorderSide(
            color: borderColor,
            width: 1,
          ),
        ),
      ),

      child: Row(
        children: [
          // ==================================================
          // BACK BUTTON
          // ==================================================

          SizedBox(
            width: 40,
            height: 40,

            child: IconButton(
              onPressed: () {
                Navigator.pop(context);
              },

              padding: EdgeInsets.zero,

              // السهم ثابت ناحية الشمال
              icon: const Icon(
                Icons.chevron_left,

                // يمنع Flutter من قلب السهم في العربي
                textDirection:
                TextDirection.ltr,

                size: 28,
              ),

              color:
              primaryTextColor,

              style:
              IconButton.styleFrom(
                backgroundColor:
                Colors.transparent,

                padding: EdgeInsets.zero,

                minimumSize:
                const Size(40, 40),

                tapTargetSize:
                MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),

          const SizedBox(width: 4),

          // ==================================================
          // AI ICON
          // ==================================================

          Container(
            width: 43,
            height: 43,

            decoration: BoxDecoration(
              color:
              const Color(0xFF72FF00),

              borderRadius:
              BorderRadius.circular(13),

              boxShadow: [
                BoxShadow(
                  color:
                  const Color(0xFF72FF00)
                      .withValues(
                    alpha: 0.18,
                  ),

                  blurRadius: 14,
                ),
              ],
            ),

            child: const Center(
              child: Text(
                '🤖',

                style:
                TextStyle(
                  fontSize: 23,
                ),
              ),
            ),
          ),

          const SizedBox(width: 12),

          // ==================================================
          // TITLE
          // ==================================================

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,

              children: [
                Text(
                  'FitPro AI Coach',

                  style: TextStyle(
                    color:
                    primaryTextColor,

                    fontSize: 16,

                    fontWeight:
                    FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 3),

                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,

                      decoration:
                      const BoxDecoration(
                        color:
                        Color(0xFF72FF00),

                        shape:
                        BoxShape.circle,
                      ),
                    ),

                    const SizedBox(
                      width: 5,
                    ),

                    Text(
                      isArabic
                          ? 'متصل · مدرب الذكاء الاصطناعي'
                          : 'Online · Powered by AI RAG',

                      style:
                      const TextStyle(
                        color:
                        Color(0xFF72FF00),

                        fontSize: 11,

                        fontWeight:
                        FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          IconButton(
            onPressed: onServerSettings,
            icon: const Icon(Icons.dns_outlined, size: 19),
            color: secondaryTextColor,
            tooltip: isArabic ? 'إعدادات السيرفر' : 'Server Settings',
          ),

          IconButton(
            onPressed: onClear,
            icon: const Icon(Icons.refresh, size: 20),
            color: primaryTextColor,
            tooltip: isArabic ? 'محادثة جديدة' : 'Clear Chat',
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Suggestion Chips
// ============================================================

class _SuggestionChips extends StatelessWidget {
  final ValueChanged<String> onSelected;

  const _SuggestionChips({required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final suggestions = [
      'كم سعراتي اليومية؟',
      'Daily calories?',
      'اقترح تمرين صدر',
      'Chest workout',
      'كيف أصلح السكوات؟',
      'Fix squat form',
      'بدائل الأطعمة',
      'Food alternatives',
    ];

    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: suggestions.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final text = suggestions[index];
          return ActionChip(
            label: Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
            backgroundColor: const Color(0xFF72FF00).withValues(alpha: 0.15),
            side: BorderSide(color: const Color(0xFF72FF00).withValues(alpha: 0.3)),
            onPressed: () => onSelected(text),
          );
        },
      ),
    );
  }
}

// ============================================================
// Chat Message
// ============================================================

class _ChatMessage {
  final String text;
  final bool isUser;
  final String time;

  const _ChatMessage({
    required this.text,
    required this.isUser,
    required this.time,
  });
}

// ============================================================
// Chat Bubble
// ============================================================

class _ChatBubble extends StatelessWidget {
  final _ChatMessage message;

  final bool isDark;
  final Color cardColor;
  final Color primaryTextColor;
  final Color secondaryTextColor;

  const _ChatBubble({
    required this.message,
    required this.isDark,
    required this.cardColor,
    required this.primaryTextColor,
    required this.secondaryTextColor,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;

    return Padding(
      padding:
      const EdgeInsets.only(
        bottom: 16,
      ),

      child: Row(
        mainAxisAlignment:
        isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,

        crossAxisAlignment:
        CrossAxisAlignment.end,

        children: [
          // ==================================================
          // AI ICON
          // ==================================================

          if (!isUser)
            Padding(
              padding:
              const EdgeInsets.only(
                right: 9,
              ),

              child: Container(
                width: 32,
                height: 32,

                decoration:
                BoxDecoration(
                  color:
                  const Color(
                    0xFF72FF00,
                  ),

                  borderRadius:
                  BorderRadius.circular(
                    10,
                  ),
                ),

                child: const Center(
                  child: Text(
                    '🤖',

                    style:
                    TextStyle(
                      fontSize: 17,
                    ),
                  ),
                ),
              ),
            ),

          // ==================================================
          // MESSAGE + TIME
          // ==================================================

          Flexible(
            child: Column(
              crossAxisAlignment:
              isUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,

              children: [
                Container(
                  constraints:
                  const BoxConstraints(
                    maxWidth: 310,
                  ),

                  padding:
                  const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 13,
                  ),

                  decoration:
                  BoxDecoration(
                    color: isUser
                        ? const Color(
                      0xFF8BFF38,
                    )
                        : cardColor,

                    borderRadius:
                    BorderRadius.only(
                      topLeft:
                      const Radius.circular(
                        19,
                      ),

                      topRight:
                      const Radius.circular(
                        19,
                      ),

                      bottomLeft:
                      Radius.circular(
                        isUser ? 19 : 5,
                      ),

                      bottomRight:
                      Radius.circular(
                        isUser ? 5 : 19,
                      ),
                    ),

                    border: isUser
                        ? null
                        : Border.all(
                      color:
                      isDark
                          ? const Color(
                        0xFF303130,
                      )
                          : const Color(
                        0xFFDCE5DD,
                      ),
                    ),
                  ),

                  child: _buildFormattedText(
                    message.text,
                    textDirection: _messageDirection(message.text),
                    baseStyle: TextStyle(
                      color: isUser ? Colors.black : primaryTextColor,
                      fontSize: 14,
                      height: 1.45,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  message.time,

                  style: TextStyle(
                    color:
                    secondaryTextColor,

                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Message Input
// ============================================================

class _MessageInput
    extends StatelessWidget {
  final TextEditingController controller;

  final bool isDark;
  final bool isArabic;
  final Color cardColor;
  final Color borderColor;
  final Color primaryTextColor;
  final Color secondaryTextColor;

  final VoidCallback onSend;

  const _MessageInput({
    required this.controller,
    required this.isDark,
    required this.isArabic,
    required this.cardColor,
    required this.borderColor,
    required this.primaryTextColor,
    required this.secondaryTextColor,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
      const EdgeInsets.fromLTRB(
        16,
        10,
        16,
        12,
      ),

      decoration: BoxDecoration(
        color: cardColor,

        border: Border(
          top: BorderSide(
            color: borderColor,
            width: 1,
          ),
        ),
      ),

      child: Row(
        children: [
          // ==================================================
          // TEXT FIELD
          // ==================================================

          Expanded(
            child: TextField(
              controller: controller,

              minLines: 1,
              maxLines: 4,

              textInputAction:
              TextInputAction.newline,

              style: TextStyle(
                color:
                primaryTextColor,

                fontSize: 13,
              ),

              decoration:
              InputDecoration(
                hintText: isArabic
                    ? 'اسأل المدرب الذكي...'
                    : 'Ask your AI coach...',

                hintStyle:
                TextStyle(
                  color:
                  secondaryTextColor,

                  fontSize: 13,
                ),

                filled: true,

                fillColor: isDark
                    ? const Color(
                  0xFF101110,
                )
                    : const Color(
                  0xFFF1F4F1,
                ),

                contentPadding:
                const EdgeInsets
                    .symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),

                border:
                OutlineInputBorder(
                  borderRadius:
                  BorderRadius.circular(
                    18,
                  ),

                  borderSide:
                  BorderSide.none,
                ),
              ),

              onSubmitted: (_) {
                onSend();
              },
            ),
          ),

          const SizedBox(width: 9),

          // ==================================================
          // SEND BUTTON
          // ==================================================

          SizedBox(
            width: 45,
            height: 45,

            child: IconButton(
              onPressed: onSend,

              padding:
              EdgeInsets.zero,

              style:
              IconButton.styleFrom(
                backgroundColor:
                const Color(
                  0xFF72FF00,
                ),

                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(
                    14,
                  ),
                ),
              ),

              icon: const Icon(
                Icons.arrow_upward,
                color: Colors.black,
                size: 21,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Message Direction
// ============================================================

TextDirection _messageDirection(
    String text,
    ) {
  // ==========================================================
  // Detect Arabic
  // ==========================================================

  final arabicRegex = RegExp(
    r'[\u0600-\u06FF]',
  );

  if (arabicRegex.hasMatch(text)) {
    return TextDirection.rtl;
  }

  return TextDirection.ltr;
}

Widget _buildFormattedText(
  String text, {
  required TextDirection textDirection,
  required TextStyle baseStyle,
}) {
  final spans = <InlineSpan>[];
  final regex = RegExp(r'\*\*(.+?)\*\*');
  var currentIndex = 0;

  for (final match in regex.allMatches(text)) {
    if (match.start > currentIndex) {
      spans.add(TextSpan(text: text.substring(currentIndex, match.start)));
    }
    spans.add(
      TextSpan(
        text: match.group(1),
        style: baseStyle.copyWith(fontWeight: FontWeight.w800),
      ),
    );
    currentIndex = match.end;
  }

  if (currentIndex < text.length) {
    spans.add(TextSpan(text: text.substring(currentIndex)));
  }

  return Text.rich(
    TextSpan(style: baseStyle, children: spans),
    textDirection: textDirection,
  );
}