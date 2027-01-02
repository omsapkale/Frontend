import 'mp_models.dart';

/// Categories for the devotional Morning Program notification system.
enum MpNotificationCategory {
  fullAttendance,
  oneAbsent,
  twoOrMoreAbsent,
  oneLate,
  mixed,
  allLate,
  allAbsent,
}

/// Generated combined notification payload (short push preview + full in-app body).
class MpNotificationMessage {
  const MpNotificationMessage({
    required this.category,
    required this.templateIndex,
    required this.title,
    required this.previewBody,
    required this.fullBody,
    required this.signature,
  });

  final MpNotificationCategory category;
  final int templateIndex;
  final String title;
  final String previewBody;
  final String fullBody;

  /// Canonical signature used to suppress duplicate pushes on identical saves.
  final String signature;
}

/// Generates warm, encouraging, non-judgmental devotional notifications for
/// Morning Program attendance with smart rotation and duplicate suppression.
class MpNotificationEngine {
  MpNotificationEngine();

  final Map<String, int> _lastTemplateIndex = <String, int>{};
  final Map<String, String> _lastSentSignature = <String, String>{};
  final Map<String, Set<int>> _sentMilestones = <String, Set<int>>{};

  /// Builds ONE combined notification for a devotee's attendance entries on
  /// [dateKey], returning `null` if:
  /// - any activity is still `UNMARKED` or `ON_BREAK` (never treat unsubmitted
  ///   as absent), or
  /// - the exact same attendance signature was already sent (duplicate/edit
  ///   suppression).
  MpNotificationMessage? buildForSubmission({
    required String devoteeId,
    required String devoteeName,
    required String dateKey,
    required List<MpActivityEntry> entries,
  }) {
    if (entries.isEmpty) return null;
    if (entries.any(
      (e) =>
          e.status == MpAttendanceStatus.unmarked ||
          e.status == MpAttendanceStatus.onBreak,
    )) {
      return null;
    }

    final signature = '$dateKey|'
        '${entries.map((e) => '${e.activityCode}:${e.status.apiValue}').join(',')}';
    final key = '$devoteeId|$dateKey';
    if (_lastSentSignature[key] != null) {
      // Do not send another push on identical re-saves or post-submission edits.
      return null;
    }

    final firstName = devoteeName.trim().split(' ').first;
    final category = classify(entries);
    final summaryLines = entries.map(_formatEntryLine).join('\n');

    final templates = _templatesFor(
      category: category,
      firstName: firstName,
      entries: entries,
      summaryLines: summaryLines,
    );

    final rotationKey = '$devoteeId|${category.name}';
    final prevIdx = _lastTemplateIndex[rotationKey];
    final nextIdx =
        prevIdx == null ? 0 : (prevIdx + 1) % templates.length;
    _lastTemplateIndex[rotationKey] = nextIdx;
    _lastSentSignature[key] = signature;

    final body = templates[nextIdx];
    final title = _titleFor(category);
    final preview = _previewFor(category, entries);

    return MpNotificationMessage(
      category: category,
      templateIndex: nextIdx,
      title: title,
      previewBody: preview,
      fullBody: body,
      signature: signature,
    );
  }

  /// Classifies any combination of PRESENT / LATE / ABSENT (all 3^n combos).
  static MpNotificationCategory classify(List<MpActivityEntry> entries) {
    final total = entries.length;
    final presentCount =
        entries.where((e) => e.status == MpAttendanceStatus.present).length;
    final lateCount =
        entries.where((e) => e.status == MpAttendanceStatus.late).length;
    final absentCount =
        entries.where((e) => e.status == MpAttendanceStatus.absent).length;

    if (presentCount == total) return MpNotificationCategory.fullAttendance;
    if (absentCount == total) return MpNotificationCategory.allAbsent;
    if (lateCount == total) return MpNotificationCategory.allLate;
    if (absentCount == 1 && lateCount == 0 && presentCount == total - 1) {
      return MpNotificationCategory.oneAbsent;
    }
    if (lateCount == 1 && absentCount == 0 && presentCount == total - 1) {
      return MpNotificationCategory.oneLate;
    }
    if (absentCount >= 2 && lateCount == 0) {
      return MpNotificationCategory.twoOrMoreAbsent;
    }
    return MpNotificationCategory.mixed;
  }

  /// Builds a milestone notification once per (devoteeId, milestone).
  String? buildMilestoneIfNew({
    required String devoteeId,
    required int consecutiveFullDays,
  }) {
    const milestones = <int>[7, 15, 30];
    if (!milestones.contains(consecutiveFullDays)) return null;
    final sent = _sentMilestones.putIfAbsent(devoteeId, () => <int>{});
    if (!sent.add(consecutiveFullDays)) return null;

    return switch (consecutiveFullDays) {
      7 => 'Jaya! Hari Bol! 🎉\n\n'
          'Seven consecutive days of complete Morning Program attendance!\n\n'
          'Your dedication to Krishna consciousness is inspiring.\n\n'
          'Keep nurturing this beautiful habit and progressing in bhakti!',
      15 => 'Hari Bol! 🌺\n\n'
          '15 days of consistent Morning Program attendance!\n\n'
          'Your regularity is helping you build a strong foundation in devotional life.\n\n'
          'Keep going!',
      30 => 'Jaya Śrīla Prabhupāda! 🙏\n\n'
          '30 days of complete Morning Program attendance!\n\n'
          'What a beautiful milestone!\n\n'
          'May you continue strengthening your relationship with Krishna through hearing, chanting and remembering Him.',
      _ => null,
    };
  }

  /// Reminder for MP Incharge when residents still have unmarked activities.
  static String buildUnmarkedReminder(int unmarkedCount) =>
      'Hare Krishna! $unmarkedCount resident${unmarkedCount == 1 ? '' : 's'} '
      'still have unmarked Morning Program activities today. '
      'Please update attendance when you get a moment. 🙏';

  static String _formatEntryLine(MpActivityEntry e) => switch (e.status) {
        MpAttendanceStatus.present => '✓ ${e.activityName} – Present',
        MpAttendanceStatus.late => '◷ ${e.activityName} – Late',
        MpAttendanceStatus.absent => '– ${e.activityName} – Not attended',
        MpAttendanceStatus.onBreak => '• ${e.activityName} – On Break',
        MpAttendanceStatus.unmarked => '◦ ${e.activityName} – Unmarked',
      };

  static String _titleFor(MpNotificationCategory category) => switch (category) {
        MpNotificationCategory.fullAttendance => 'Hari Bol! Full Morning Program 🌸',
        MpNotificationCategory.oneAbsent => 'Hari Bol! Morning Program Update',
        MpNotificationCategory.twoOrMoreAbsent => 'Hare Krishna! Morning Program Update',
        MpNotificationCategory.oneLate => 'Hari Bol! Thank you for joining',
        MpNotificationCategory.mixed => 'Hari Bol! Morning Program Summary',
        MpNotificationCategory.allLate => 'Hari Bol! Complete Morning Program',
        MpNotificationCategory.allAbsent => 'Hare Krishna! Hope you are well',
      };

  static String _previewFor(
    MpNotificationCategory category,
    List<MpActivityEntry> entries,
  ) {
    final present =
        entries.where((e) => e.status == MpAttendanceStatus.present).length;
    final late =
        entries.where((e) => e.status == MpAttendanceStatus.late).length;
    final absent =
        entries.where((e) => e.status == MpAttendanceStatus.absent).length;
    return switch (category) {
      MpNotificationCategory.fullAttendance =>
        'You attended all ${entries.length} activities today. Keep going!',
      MpNotificationCategory.oneAbsent =>
        'You attended $present of ${entries.length} activities today.',
      MpNotificationCategory.twoOrMoreAbsent =>
        'Tomorrow is a fresh opportunity to begin with Krishna.',
      MpNotificationCategory.oneLate =>
        'You joined all ${entries.length} activities today. Appreciate your effort!',
      MpNotificationCategory.mixed =>
        '$present Present, $late Late, $absent Not attended — tap to view details.',
      MpNotificationCategory.allLate =>
        'You attended all ${entries.length} activities today. Appreciate your effort!',
      MpNotificationCategory.allAbsent =>
        'We missed your association today. Hope to see you tomorrow!',
    };
  }

  static List<String> _templatesFor({
    required MpNotificationCategory category,
    required String firstName,
    required List<MpActivityEntry> entries,
    required String summaryLines,
  }) {
    final missedActivity = entries
        .firstWhere(
          (e) => e.status == MpAttendanceStatus.absent,
          orElse: () => entries.first,
        )
        .activityName;
    final lateActivity = entries
        .firstWhere(
          (e) => e.status == MpAttendanceStatus.late,
          orElse: () => entries.first,
        )
        .activityName;

    final count = entries.length;
    final countWord = switch (count) {
      1 => 'One',
      2 => 'Two',
      3 => 'Three',
      4 => 'Four',
      5 => 'Five',
      6 => 'Six',
      _ => '$count',
    };
    final countLower = countWord.toLowerCase();

    return switch (category) {
      MpNotificationCategory.fullAttendance => [
          'Hari Bol $firstName! 🌸\n\n'
              'What a wonderful start to your day! You attended the complete Morning Program today.\n\n'
              '$summaryLines\n\n'
              'Keep nurturing this beautiful habit of beginning your day with Krishna.',
          'Jaya Śrīla Prabhupāda! 🙏\n\n'
              '$countWord beautiful opportunities to associate with Krishna, and you made the most of them today!\n\n'
              '\'Always think of Me, become My devotee, worship Me and offer your homage unto Me.\'\n'
              '— Bhagavad-gita 18.65\n\n'
              'Keep progressing in Krishna consciousness!',
          'Hari Bol! 🌺\n\n'
              'Another beautiful morning in Krishna\'s service!\n\n'
              'Your consistency in attending the Morning Program is worth appreciating.\n\n'
              'Keep going, one morning at a time!',
          'Radhe Radhe $firstName! 💛\n\n'
              'Krishna conscious mornings create beautiful spiritual habits.\n\n'
              'So happy to see you complete all $countLower activities today!\n\n'
              'May you continue progressing in bhakti.',
        ],
      MpNotificationCategory.oneAbsent => [
          'Hari Bol $firstName! 🙏\n\n'
              'You attended most of today\'s Morning Program! That\'s wonderful.\n\n'
              'You couldn\'t make it to $missedActivity today, but every new morning brings another opportunity to reconnect with Krishna.\n\n'
              'Keep going! 🌸',
          'Hare Krishna!\n\n'
              'A beautiful morning of devotional activities!\n\n'
              'We hope you get the opportunity to attend $missedActivity tomorrow as well.\n\n'
              'Every step in bhakti matters.',
          'Hari Bol! 🌺\n\n'
              'You made time for Krishna today.\n\n'
              'Keep nurturing that connection and gradually strengthen your morning sadhana.\n\n'
              'Consistency is built one sincere effort at a time.',
        ],
      MpNotificationCategory.twoOrMoreAbsent => [
          'Hare Krishna $firstName! 🙏\n\n'
              'We hope your day is going well.\n\n'
              'Today\'s Morning Program had a few activities you couldn\'t attend.\n\n'
              'Don\'t lose heart. Tomorrow is another opportunity to begin your morning with Krishna!\n\n'
              'Looking forward to seeing you.',
          'Hari Bol! 🌸\n\n'
              'Spiritual progress is a journey, not a race.\n\n'
              'Whatever today\'s circumstances were, keep your determination strong and take another step towards Krishna tomorrow.',
          'Hare Krishna!\n\n'
              'We missed your association in some parts of today\'s Morning Program.\n\n'
              'Hope to see you participate more tomorrow.\n\n'
              'Your association is valuable! 💛',
        ],
      MpNotificationCategory.oneLate => [
          'Hari Bol $firstName! 🌼\n\n'
              'You made it to $lateActivity today, even though a little late!\n\n'
              'We appreciate your effort.\n\n'
              'Let\'s try to be there on time tomorrow and make the most of our association.',
          'Hare Krishna!\n\n'
              'Better late than never!\n\n'
              'We\'re happy you could participate in $lateActivity.\n\n'
              'Let\'s gradually work towards beginning our sadhana on time. 🙏',
        ],
      MpNotificationCategory.mixed => [
          'Hari Bol $firstName! 🌸\n\n'
              'Thank you for participating in today\'s Morning Program!\n\n'
              'Your attendance today:\n\n'
              '$summaryLines\n\n'
              'We appreciate your efforts.\n\n'
              'Let\'s continue strengthening our morning sadhana, one day at a time!\n\n'
              'Tomorrow is another beautiful opportunity to serve Krishna. 🙏',
        ],
      MpNotificationCategory.allLate => [
          'Hari Bol $firstName! 🌸\n\n'
              'We\'re happy you participated in today\'s complete Morning Program!\n\n'
              'You attended all $countLower activities, although a little later than scheduled.\n\n'
              'Let\'s gradually work towards being on time so you can make the most of every opportunity for hearing and chanting.\n\n'
              'Keep going!',
        ],
      MpNotificationCategory.allAbsent => [
          'Hare Krishna $firstName! 🙏\n\n'
              'We hope everything is going well.\n\n'
              'We missed your association in today\'s Morning Program.\n\n'
              'Don\'t be discouraged. Every new day brings another opportunity to reconnect with Krishna through hearing, chanting and devotional service.\n\n'
              'Hope to see you tomorrow! 🌸',
        ],
    };
  }
}
