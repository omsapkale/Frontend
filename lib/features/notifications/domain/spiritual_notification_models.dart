/// The 7 primary emotional encouragement categories.
///
/// Activity patterns are treated strictly as *candidate indicators*, never as
/// psychological diagnoses.
enum SpiritualCategory {
  guilt(
    apiKey: 'GUILT',
    label: 'Guilt After a Hard Day',
    shortLabel: 'Fresh Start',
    emotionalNeed: 'Reassurance, forgiveness, hope and a fresh beginning.',
    description: 'Gentle reminders that one hard day never defines your bhakti.',
    primaryReference: 'BG 9.31',
    defaultActionLabel: 'Begin Today\'s Sadhana',
    defaultActionRoute: '/sadhana/log',
    priority: 4,
  ),
  laziness(
    apiKey: 'LAZINESS',
    label: 'Procrastination & Delay',
    shortLabel: 'Begin Small',
    emotionalNeed: 'Enthusiasm, discipline and a small push to begin.',
    description: 'Encourages taking one small, sincere devotional step.',
    primaryReference: 'NOI 3',
    defaultActionLabel: 'Start One Activity',
    defaultActionRoute: '/sadhana/log',
    priority: 5,
  ),
  discouragement(
    apiKey: 'DISCOURAGEMENT',
    label: 'Slow Progress',
    shortLabel: 'Patience',
    emotionalNeed: 'Recognition, confidence, patience and hope.',
    description: 'Reminds you that sincere spiritual effort is never wasted.',
    primaryReference: 'BG 2.40',
    defaultActionLabel: 'View Your Progress',
    defaultActionRoute: '/sadhana/analytics',
    priority: 3,
  ),
  disconnection(
    apiKey: 'DISCONNECTION',
    label: 'Feeling Disconnected',
    shortLabel: 'Reconnect',
    emotionalNeed: 'Remembrance, closeness to Krishna and spiritual purpose.',
    description: 'Invites a quiet moment of chanting, hearing or remembrance.',
    primaryReference: 'BG 9.34',
    defaultActionLabel: 'Open Sadhana Card',
    defaultActionRoute: '/sadhana/log',
    priority: 2,
  ),
  pride(
    apiKey: 'PRIDE',
    label: 'Gratitude After a Good Week',
    shortLabel: 'Humility',
    emotionalNeed: 'Humility, gratitude, service attitude and steadiness.',
    description: 'Celebrates consistency while keeping focus on humble service.',
    primaryReference: 'BG 13.8–12',
    defaultActionLabel: 'Review Weekly Summary',
    defaultActionRoute: '/sadhana/report',
    priority: 6,
  ),
  missingDays(
    apiKey: 'MISSING_DAYS',
    label: 'Returning After a Break',
    shortLabel: 'Welcome Back',
    emotionalNeed: 'Acceptance, welcome and a non-judgmental return.',
    description: 'Welcomes you back gently without guilt or pressure.',
    primaryReference: 'BG 6.40',
    defaultActionLabel: 'Resume Today\'s Sadhana',
    defaultActionRoute: '/sadhana/log',
    priority: 1, // Highest priority after an extended absence.
  ),
  overwhelmed(
    apiKey: 'OVERWHELMED',
    label: 'Feeling Overwhelmed',
    shortLabel: 'One Step',
    emotionalNeed: 'Simplicity, clarity and manageable next steps.',
    description: 'Helps simplify your next devotional step peacefully.',
    primaryReference: 'BG 12.9',
    defaultActionLabel: 'See Today\'s List',
    defaultActionRoute: '/sadhana/log',
    priority: 4,
  );

  const SpiritualCategory({
    required this.apiKey,
    required this.label,
    required this.shortLabel,
    required this.emotionalNeed,
    required this.description,
    required this.primaryReference,
    required this.defaultActionLabel,
    required this.defaultActionRoute,
    required this.priority,
  });

  final String apiKey;
  final String label;
  final String shortLabel;
  final String emotionalNeed;
  final String description;
  final String primaryReference;
  final String defaultActionLabel;
  final String defaultActionRoute;

  /// Lower number = higher priority when multiple candidate signals qualify.
  final int priority;

  static SpiritualCategory? fromApiKey(String? key) {
    if (key == null) return null;
    for (final c in SpiritualCategory.values) {
      if (c.apiKey == key.toUpperCase()) return c;
    }
    return null;
  }
}

/// Devotional tone tags for variety across messages.
enum SpiritualTone {
  reassuring('Reassuring'),
  encouraging('Encouraging'),
  motivational('Motivational'),
  reflective('Reflective'),
  humble('Humble'),
  welcoming('Welcoming'),
  peaceful('Peaceful'),
  actionOriented('Action-oriented');

  const SpiritualTone(this.label);

  final String label;
}

/// Verification gate ensuring unverified translations are flagged clearly.
enum ScriptureVerificationStatus {
  verified('Verified'),
  pendingHumanReview('Pending BBT Verification');

  const ScriptureVerificationStatus(this.label);

  final String label;
}

/// Approval gate so only approved messages enter production delivery.
enum ContentApprovalStatus {
  approved('Approved'),
  draft('Draft'),
  disabled('Disabled');

  const ContentApprovalStatus(this.label);

  final String label;
}

/// Separate scripture entity — NEVER mixed with paraphrased notification copy.
class ScriptureReference {
  const ScriptureReference({
    required this.id,
    required this.shortRef,
    required this.bookName,
    this.chapter,
    required this.verse,
    this.originalText,
    this.transliteration,
    required this.scriptureTranslationNote,
    required this.spiritualTheme,
    required this.sourceUrl,
    required this.verificationStatus,
  });

  final String id;
  final String shortRef;
  final String bookName;
  final int? chapter;
  final String verse;

  /// Original Sanskrit/Bengali verse — populated only after human BBT verification.
  final String? originalText;

  /// Transliteration — populated only after human BBT verification.
  final String? transliteration;

  /// Verified summary/placeholder note; never fabricates a copyrighted BBT quote.
  final String scriptureTranslationNote;

  final String spiritualTheme;
  final String sourceUrl;
  final ScriptureVerificationStatus verificationStatus;
}

/// Individual curated encouragement notification template.
class SpiritualNotificationTemplate {
  const SpiritualNotificationTemplate({
    required this.id,
    required this.category,
    required this.scriptureId,
    required this.title,
    required this.body,
    required this.spiritualExplanation,
    required this.suggestedActionLabel,
    required this.suggestedActionRoute,
    required this.tone,
    this.languageCode = 'en',
    this.approvalStatus = ContentApprovalStatus.approved,
  });

  final String id;
  final SpiritualCategory category;
  final String scriptureId;

  /// Push title (25–45 chars target).
  final String title;

  /// Original devotional message — NEVER presented as a direct quote.
  final String body;

  final String spiritualExplanation;
  final String suggestedActionLabel;
  final String suggestedActionRoute;
  final SpiritualTone tone;
  final String languageCode;
  final ContentApprovalStatus approvalStatus;
}

/// Per-user spiritual notification preferences.
///
/// Quiet hours and daily limit can adapt from each user's Sadhana activity
/// (`autoAdaptFromActivity = true`), while always respecting manual overrides.
class SpiritualNotificationPreferences {
  const SpiritualNotificationPreferences({
    this.enabled = true,
    this.enabledCategories = const <SpiritualCategory>{
      SpiritualCategory.guilt,
      SpiritualCategory.laziness,
      SpiritualCategory.discouragement,
      SpiritualCategory.disconnection,
      SpiritualCategory.pride,
      SpiritualCategory.missingDays,
      SpiritualCategory.overwhelmed,
    },
    this.dailyLimit = 1,
    this.autoAdaptFromActivity = true,
    this.quietHoursStartHour = 22,
    this.quietHoursStartMinute = 0,
    this.quietHoursEndHour = 4,
    this.quietHoursEndMinute = 30,
    this.languageCode = 'en',
    this.timezone = 'Asia/Kolkata',
  });

  final bool enabled;
  final Set<SpiritualCategory> enabledCategories;
  final int dailyLimit;
  final bool autoAdaptFromActivity;
  final int quietHoursStartHour;
  final int quietHoursStartMinute;
  final int quietHoursEndHour;
  final int quietHoursEndMinute;
  final String languageCode;
  final String timezone;

  bool isWithinQuietHours(DateTime localTime) {
    final nowMins = localTime.hour * 60 + localTime.minute;
    final startMins = quietHoursStartHour * 60 + quietHoursStartMinute;
    final endMins = quietHoursEndHour * 60 + quietHoursEndMinute;
    if (startMins == endMins) return false;
    if (startMins < endMins) {
      return nowMins >= startMins && nowMins < endMins;
    }
    // Overnight window (e.g. 22:00 -> 04:30)
    return nowMins >= startMins || nowMins < endMins;
  }

  String get quietHoursLabel {
    String fmt(int h, int m) =>
        '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
    return '${fmt(quietHoursStartHour, quietHoursStartMinute)} – ${fmt(quietHoursEndHour, quietHoursEndMinute)}';
  }

  SpiritualNotificationPreferences copyWith({
    bool? enabled,
    Set<SpiritualCategory>? enabledCategories,
    int? dailyLimit,
    bool? autoAdaptFromActivity,
    int? quietHoursStartHour,
    int? quietHoursStartMinute,
    int? quietHoursEndHour,
    int? quietHoursEndMinute,
    String? languageCode,
    String? timezone,
  }) {
    return SpiritualNotificationPreferences(
      enabled: enabled ?? this.enabled,
      enabledCategories: enabledCategories ?? this.enabledCategories,
      dailyLimit: dailyLimit ?? this.dailyLimit,
      autoAdaptFromActivity:
          autoAdaptFromActivity ?? this.autoAdaptFromActivity,
      quietHoursStartHour: quietHoursStartHour ?? this.quietHoursStartHour,
      quietHoursStartMinute:
          quietHoursStartMinute ?? this.quietHoursStartMinute,
      quietHoursEndHour: quietHoursEndHour ?? this.quietHoursEndHour,
      quietHoursEndMinute: quietHoursEndMinute ?? this.quietHoursEndMinute,
      languageCode: languageCode ?? this.languageCode,
      timezone: timezone ?? this.timezone,
    );
  }
}

/// Candidate indicator derived from Sadhana activity patterns.
class SpiritualSignalInput {
  const SpiritualSignalInput({
    this.consecutiveMissedDays = 0,
    this.incompleteActivitiesToday = 0,
    this.decliningWeeksCount = 0,
    this.recentGoodWeek = false,
    this.lateSubmissionsLastWeek = 0,
    this.decliningHearingOrChanting = false,
    this.typicalBedtimeHour,
    this.typicalWakeHour,
  });

  final int consecutiveMissedDays;
  final int incompleteActivitiesToday;
  final int decliningWeeksCount;
  final bool recentGoodWeek;
  final int lateSubmissionsLastWeek;
  final bool decliningHearingOrChanting;
  final int? typicalBedtimeHour;
  final int? typicalWakeHour;
}

/// Delivered / logged spiritual notification history entry.
class SpiritualNotificationRecord {
  const SpiritualNotificationRecord({
    required this.id,
    required this.template,
    required this.scripture,
    required this.sentAt,
    this.openedAt,
    this.actionTaken = false,
    this.deliveryStatus = 'DELIVERED',
  });

  final String id;
  final SpiritualNotificationTemplate template;
  final ScriptureReference scripture;
  final DateTime sentAt;
  final DateTime? openedAt;
  final bool actionTaken;
  final String deliveryStatus;

  SpiritualNotificationRecord copyWith({
    DateTime? openedAt,
    bool? actionTaken,
  }) {
    return SpiritualNotificationRecord(
      id: id,
      template: template,
      scripture: scripture,
      sentAt: sentAt,
      openedAt: openedAt ?? this.openedAt,
      actionTaken: actionTaken ?? this.actionTaken,
      deliveryStatus: deliveryStatus,
    );
  }
}
