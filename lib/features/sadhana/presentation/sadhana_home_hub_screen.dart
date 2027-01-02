import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/session/session_models.dart';
import '../../../shared/widgets/app_sliding_pill_tabs.dart';
import '../../morning_program/data/mp_repository.dart';
import '../../morning_program/domain/mp_models.dart';
import '../../morning_program/presentation/my_morning_program_screen.dart';
import 'sadhana_analytics_screen.dart';

/// Unified `Sadhana` home hub allowing eligible devotees to switch smoothly
/// between **Daily Sadhana** and **My Morning Program** right below the hero
/// banner — without breaking the symmetrical `2 + (+) + 2` bottom bar.
///
/// Visibility rules:
/// - **Preachers:** hidden (MP Incharge never marks senior preachers; preachers
///   keep self-logging MA/NA/TA & Class inside Daily Sadhana).
/// - **Active Residents & Temporarily Inactive devotees:** shown.
/// - **Non-Residents:** shown read-only *only* if they have past MP history;
///   hidden otherwise.
class SadhanaHomeHubScreen extends ConsumerStatefulWidget {
  const SadhanaHomeHubScreen({super.key});

  @override
  ConsumerState<SadhanaHomeHubScreen> createState() =>
      _SadhanaHomeHubScreenState();
}

class _SadhanaHomeHubScreenState extends ConsumerState<SadhanaHomeHubScreen> {
  int _selected = 0; // 0 = Daily Sadhana, 1 = Morning Program
  bool _nonResidentHasHistory = false;
  String? _checkedHistoryForUserId;

  Future<void> _checkNonResidentHistory(String userId) async {
    _checkedHistoryForUserId = userId;
    final res = await ref
        .read(morningProgramRepositoryProvider)
        .fetchMyMorningProgram();
    if (!mounted) return;
    if (res case MpSuccess<MpDevoteeHistory>(:final data)) {
      final hasHistory = data.days.isNotEmpty;
      if (hasHistory != _nonResidentHasHistory) {
        setState(() => _nonResidentHasHistory = hasHistory);
      }
    }
  }

  Widget _buildSwitcher() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: AppSlidingPillTabs<int>(
        values: const [0, 1],
        selected: _selected,
        labelBuilder: (i) =>
            i == 0 ? 'Daily Sadhana' : 'Morning Program',
        onSelected: (i) {
          if (i != _selected) setState(() => _selected = i);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final isPreacher = user?.isPreacher ?? false;
    final isNonResident =
        user?.residenceStatus == ResidenceStatus.nonResident;

    if (!isPreacher && isNonResident && user != null) {
      if (_checkedHistoryForUserId != user.id) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _checkedHistoryForUserId != user.id) {
            _checkNonResidentHistory(user.id);
          }
        });
      }
    }

    final showMpTab =
        !isPreacher && (!isNonResident || _nonResidentHasHistory);

    // If role/status changed away from eligible while viewing MP tab, snap back.
    final effectiveSelected = showMpTab ? _selected : 0;

    if (!showMpTab) {
      return const SadhanaAnalyticsScreen(
        key: ValueKey('home-sadhana'),
        embedded: true,
      );
    }

    final switcher = _buildSwitcher();
    return PopScope(
      canPop: effectiveSelected == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && effectiveSelected != 0) {
          setState(() => _selected = 0);
        }
      },
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final key = child.key;
          final isMp = key == const ValueKey('home-mp');
          final offset = Offset(isMp ? 0.08 : -0.08, 0);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: offset,
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: effectiveSelected == 0
            ? SadhanaAnalyticsScreen(
                key: const ValueKey('home-sadhana'),
                embedded: true,
                topSwitcher: switcher,
              )
            : MyMorningProgramScreen(
                key: const ValueKey('home-mp'),
                embedded: true,
                topSwitcher: switcher,
                readOnlyNote: isNonResident
                    ? "Non-resident — showing your past Morning Program history (read-only). New attendance isn't recorded unless you become an active resident."
                    : null,
              ),
      ),
    );
  }
}
