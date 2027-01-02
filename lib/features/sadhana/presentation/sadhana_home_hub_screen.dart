import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../shared/widgets/app_sliding_pill_tabs.dart';
import '../../morning_program/presentation/my_morning_program_screen.dart';
import 'sadhana_analytics_screen.dart';

/// Unified `Sadhana` home hub allowing every devotee & preacher to switch
/// smoothly between **Daily Sadhana** and **My Morning Program** right below
/// the hero banner — without breaking the symmetrical `2 + (+) + 2` bottom bar.
class SadhanaHomeHubScreen extends StatefulWidget {
  const SadhanaHomeHubScreen({super.key});

  @override
  State<SadhanaHomeHubScreen> createState() => _SadhanaHomeHubScreenState();
}

class _SadhanaHomeHubScreenState extends State<SadhanaHomeHubScreen> {
  int _selected = 0; // 0 = Daily Sadhana, 1 = Morning Program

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
    final switcher = _buildSwitcher();
    return PopScope(
      canPop: _selected == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selected != 0) {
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
        child: _selected == 0
            ? SadhanaAnalyticsScreen(
                key: const ValueKey('home-sadhana'),
                embedded: true,
                topSwitcher: switcher,
              )
            : MyMorningProgramScreen(
                key: const ValueKey('home-mp'),
                embedded: true,
                topSwitcher: switcher,
              ),
      ),
    );
  }
}
