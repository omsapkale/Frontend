import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/spiritual_notification_models.dart';
import 'spiritual_notification_library.dart';

/// Pure, deterministic Spiritual Notification Selection Engine.
///
/// Key guarantees:
/// - Treats activity patterns strictly as *candidate indicators*, never diagnoses.
/// - Respects master toggle, individual category toggles, daily cap, and
///   quiet hours (adaptive from user's `To Bed → Wake Up` or manual override).
/// - Anti-repetition: avoids duplicate delivery within cooldown, prefers unseen
///   messages, and rotates cleanly to oldest message when library is exhausted.
/// - Only selects `ContentApprovalStatus.approved` templates.
class SpiritualNotificationEngine {
  const SpiritualNotificationEngine({
    this.cooldown = const Duration(days: 7),
  });

  final Duration cooldown;

  /// Adapts quiet hours from individual user sleep/wake habits when enabled.
  SpiritualNotificationPreferences effectivePreferences(
    SpiritualNotificationPreferences prefs,
    SpiritualSignalInput signals,
  ) {
    if (!prefs.autoAdaptFromActivity) return prefs;
    if (signals.typicalBedtimeHour == null || signals.typicalWakeHour == null) {
      return prefs;
    }
    return prefs.copyWith(
      quietHoursStartHour: signals.typicalBedtimeHour,
      quietHoursStartMinute: 0,
      quietHoursEndHour: signals.typicalWakeHour,
      quietHoursEndMinute: 0,
    );
  }

  /// Returns candidate categories sorted by priority (highest first).
  List<SpiritualCategory> detectCandidateCategories(SpiritualSignalInput s) {
    final candidates = <SpiritualCategory>[];
    if (s.consecutiveMissedDays >= 2) {
      candidates.add(SpiritualCategory.missingDays);
    }
    if (s.decliningHearingOrChanting) {
      candidates.add(SpiritualCategory.disconnection);
    }
    if (s.decliningWeeksCount >= 2) {
      candidates.add(SpiritualCategory.discouragement);
    }
    if (s.incompleteActivitiesToday >= 5) {
      candidates.add(SpiritualCategory.overwhelmed);
    }
    if (s.incompleteActivitiesToday >= 3 && s.incompleteActivitiesToday < 5) {
      candidates.add(SpiritualCategory.guilt);
    }
    if (s.lateSubmissionsLastWeek >= 3) {
      candidates.add(SpiritualCategory.laziness);
    }
    if (s.recentGoodWeek) {
      candidates.add(SpiritualCategory.pride);
    }
    candidates.sort((a, b) => a.priority.compareTo(b.priority));
    return candidates;
  }

  /// Selects at most one appropriate template, or `null` if suppressed by
  /// preferences, quiet hours, daily limit, or no matching approved content.
  SpiritualNotificationTemplate? selectNext({
    required SpiritualSignalInput signals,
    required SpiritualNotificationPreferences preferences,
    required List<SpiritualNotificationRecord> history,
    required DateTime nowLocal,
    List<SpiritualNotificationTemplate>? library,
  }) {
    if (!preferences.enabled) return null;

    final effectivePrefs = effectivePreferences(preferences, signals);
    if (effectivePrefs.isWithinQuietHours(nowLocal)) return null;

    final sentToday = history.where((r) {
      return r.sentAt.year == nowLocal.year &&
          r.sentAt.month == nowLocal.month &&
          r.sentAt.day == nowLocal.day;
    }).length;
    if (sentToday >= effectivePrefs.dailyLimit) return null;

    final pool = (library ?? kSpiritualNotificationLibrary)
        .where((t) => t.approvalStatus == ContentApprovalStatus.approved)
        .where((t) => t.languageCode == effectivePrefs.languageCode)
        .toList();

    final eligibleCategories = detectCandidateCategories(signals)
        .where(effectivePrefs.enabledCategories.contains)
        .toList();
    if (eligibleCategories.isEmpty) return null;

    final targetCategory = eligibleCategories.first;
    final categoryPool = pool.where((t) => t.category == targetCategory).toList();
    if (categoryPool.isEmpty) return null;

    final lastSentById = <String, DateTime>{};
    for (final r in history) {
      final prev = lastSentById[r.template.id];
      if (prev == null || r.sentAt.isAfter(prev)) {
        lastSentById[r.template.id] = r.sentAt;
      }
    }

    // 1. Prefer completely unseen templates.
    final unseen = categoryPool
        .where((t) => !lastSentById.containsKey(t.id))
        .toList();
    if (unseen.isNotEmpty) return unseen.first;

    // 2. Otherwise prefer templates outside the cooldown window, oldest first.
    final outsideCooldown = categoryPool
        .where((t) => nowLocal.difference(lastSentById[t.id]!) >= cooldown)
        .toList()
      ..sort((a, b) => lastSentById[a.id]!.compareTo(lastSentById[b.id]!));
    if (outsideCooldown.isNotEmpty) return outsideCooldown.first;

    // 3. Fallback when library exhausted inside cooldown: reuse least-recently sent.
    final rotated = [...categoryPool]
      ..sort((a, b) => lastSentById[a.id]!.compareTo(lastSentById[b.id]!));
    return rotated.first;
  }
}

class SpiritualNotificationsState {
  const SpiritualNotificationsState({
    required this.preferences,
    required this.records,
  });

  final SpiritualNotificationPreferences preferences;
  final List<SpiritualNotificationRecord> records;

  SpiritualNotificationRecord? recordById(String id) {
    for (final r in records) {
      if (r.id == id) return r;
    }
    return null;
  }

  SpiritualNotificationsState copyWith({
    SpiritualNotificationPreferences? preferences,
    List<SpiritualNotificationRecord>? records,
  }) {
    return SpiritualNotificationsState(
      preferences: preferences ?? this.preferences,
      records: records ?? this.records,
    );
  }
}

/// Manages spiritual notification preferences, mock inbox history, and
/// deterministic sample previews (until backend endpoints are merged).
class SpiritualNotificationsController
    extends Notifier<SpiritualNotificationsState> {
  final SpiritualNotificationEngine _engine = const SpiritualNotificationEngine();

  @override
  SpiritualNotificationsState build() {
    final now = DateTime.now();
    // Seed 3 gentle sample encouragements so the user can test immediately.
    final samples = [
      (kSpiritualNotificationLibrary[0], now.subtract(const Duration(hours: 2))), // Guilt / Fresh Start
      (kSpiritualNotificationLibrary[30], now.subtract(const Duration(days: 1))), // Discouragement
      (kSpiritualNotificationLibrary[60], now.subtract(const Duration(days: 2))), // Pride / Gratitude
    ];
    return SpiritualNotificationsState(
      preferences: const SpiritualNotificationPreferences(),
      records: List.generate(samples.length, (i) {
        final tpl = samples[i].$1;
        return SpiritualNotificationRecord(
          id: 'sp-rec-${i + 1}',
          template: tpl,
          scripture: scriptureById(tpl.scriptureId),
          sentAt: samples[i].$2,
        );
      }),
    );
  }

  void updatePreferences(SpiritualNotificationPreferences next) {
    state = state.copyWith(preferences: next);
  }

  void toggleMaster(bool enabled) {
    state = state.copyWith(
      preferences: state.preferences.copyWith(enabled: enabled),
    );
  }

  void toggleCategory(SpiritualCategory category, bool enabled) {
    final next = Set<SpiritualCategory>.from(state.preferences.enabledCategories);
    if (enabled) {
      next.add(category);
    } else {
      next.remove(category);
    }
    state = state.copyWith(
      preferences: state.preferences.copyWith(enabledCategories: next),
    );
  }

  void markOpened(String recordId) {
    final now = DateTime.now();
    state = state.copyWith(
      records: state.records
          .map((r) => r.id == recordId && r.openedAt == null
              ? r.copyWith(openedAt: now)
              : r)
          .toList(),
    );
  }

  void markActionTaken(String recordId) {
    state = state.copyWith(
      records: state.records
          .map((r) => r.id == recordId ? r.copyWith(actionTaken: true) : r)
          .toList(),
    );
  }

  /// Generates a preview encouragement for a chosen category (respecting anti-repetition).
  SpiritualNotificationRecord? previewForCategory(SpiritualCategory category) {
    final pool = kSpiritualNotificationLibrary
        .where((t) => t.category == category)
        .toList();
    final chosen = _engine.selectNext(
      signals: SpiritualSignalInput(
        consecutiveMissedDays: category == SpiritualCategory.missingDays ? 3 : 0,
        decliningHearingOrChanting: category == SpiritualCategory.disconnection,
        decliningWeeksCount: category == SpiritualCategory.discouragement ? 2 : 0,
        incompleteActivitiesToday: category == SpiritualCategory.overwhelmed
            ? 6
            : (category == SpiritualCategory.guilt ? 3 : 0),
        lateSubmissionsLastWeek: category == SpiritualCategory.laziness ? 4 : 0,
        recentGoodWeek: category == SpiritualCategory.pride,
      ),
      preferences: state.preferences.copyWith(
        enabled: true,
        enabledCategories: {category},
        dailyLimit: 99,
        quietHoursStartHour: 0,
        quietHoursStartMinute: 0,
        quietHoursEndHour: 0,
        quietHoursEndMinute: 0,
        autoAdaptFromActivity: false,
      ),
      history: state.records,
      nowLocal: DateTime.now(),
      library: pool,
    );
    if (chosen == null) return null;
    final rec = SpiritualNotificationRecord(
      id: 'sp-rec-${DateTime.now().millisecondsSinceEpoch}',
      template: chosen,
      scripture: scriptureById(chosen.scriptureId),
      sentAt: DateTime.now(),
    );
    state = state.copyWith(records: [rec, ...state.records]);
    return rec;
  }
}

final spiritualNotificationsControllerProvider =
    NotifierProvider<SpiritualNotificationsController, SpiritualNotificationsState>(
  SpiritualNotificationsController.new,
);
