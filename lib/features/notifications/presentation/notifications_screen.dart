import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_tokens.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/app_sliding_pill_tabs.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/spiritual_notification_engine.dart';
import '../domain/notification_models.dart';
import 'notifications_controller.dart';

enum _NotificationFilter { unread, read, all }

String _relativeAge(DateTime createdAtUtc) {
  final diff = DateTime.now().toUtc().difference(createdAtUtc.toUtc());
  if (diff.isNegative || diff.inMinutes < 1) return 'now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (diff.inHours < 24) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  return '${(diff.inDays / 7).floor()}w';
}

/// Clean inbox-style Notifications screen with `Unread | Read | All` sliding
/// pill tabs, compact hairline-separated rows, live unread badge sync,
/// mark-read on tap (with full detail sheet), mark-all-read, pagination, and
/// pull-to-refresh.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  _NotificationFilter _filter = _NotificationFilter.unread;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsControllerProvider);
    final controller = ref.read(notificationsControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Notifications',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (state.unreadCount > 0)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xxs),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: context.colorScheme.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: state.isMutating
                    ? null
                    : () async {
                        final res = await controller.markAllAsRead();
                        if (!context.mounted) return;
                        if (res is NotificationSuccess<void>) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('All notifications marked as read.'),
                            ),
                          );
                        } else if (res is NotificationError<void>) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(res.failure.message)),
                          );
                        }
                      },
                icon: const Icon(Icons.done_all, size: 18),
                label: const Text('Mark all'),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: controller.refresh,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: ResponsiveConstrainedBox(
              maxWidth: AppBreakpoints.readableContentMaxWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSlidingPillTabs<_NotificationFilter>(
                    values: _NotificationFilter.values,
                    selected: _filter,
                    labelBuilder: (f) => switch (f) {
                      _NotificationFilter.unread =>
                        state.unreadCount > 0
                            ? 'Unread (${state.unreadCount})'
                            : 'Unread',
                      _NotificationFilter.read => 'Read',
                      _NotificationFilter.all => 'All',
                    },
                    onSelected: (f) => setState(() => _filter = f),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _NotificationsBody(state: state, filter: _filter),
                  const SizedBox(height: AppSpacing.lg),
                  const _SpiritualEncouragementSection(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationsBody extends ConsumerWidget {
  const _NotificationsBody({
    required this.state,
    required this.filter,
  });

  final NotificationsState state;
  final _NotificationFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(notificationsControllerProvider.notifier);
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;

    if (state.isLoading && state.items.isEmpty) {
      return const AppSkeletonList(
        itemCount: 4,
        itemHeight: 72,
        semanticLabel: 'Loading notifications',
      );
    }

    if (state.errorMessage != null && state.items.isEmpty) {
      return AppErrorState(
        message: state.errorMessage!,
        isOffline: state.isOffline,
        onRetry: controller.refresh,
      );
    }

    final filtered = switch (filter) {
      _NotificationFilter.unread =>
        state.items.where((n) => !n.read).toList(growable: false),
      _NotificationFilter.read =>
        state.items.where((n) => n.read).toList(growable: false),
      _NotificationFilter.all => state.items,
    };

    if (filtered.isEmpty) {
      final (title, message) = switch (filter) {
        _NotificationFilter.unread => (
            'You are all caught up',
            'No unread notifications right now.',
          ),
        _NotificationFilter.read => (
            'No read notifications',
            'Notifications you open will appear here.',
          ),
        _NotificationFilter.all => (
            'No notifications yet',
            'Offering alerts, lock reminders, and Seva updates will appear here.',
          ),
      };
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: colorScheme.outlineVariant, width: 0.7),
        ),
        child: Column(
          children: [
            Icon(
              Icons.notifications_none_rounded,
              size: 28,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              message,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: colorScheme.outlineVariant,
              width: 0.7,
            ),
          ),
          child: ListView.separated(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filtered.length,
            separatorBuilder: (_, _) => Divider(
              height: 1,
              thickness: 0.6,
              indent: 68,
              color: colorScheme.outlineVariant,
            ),
            itemBuilder: (context, index) => _NotificationInboxRow(
              item: filtered[index],
              isFirst: index == 0,
              isLast: index == filtered.length - 1,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Tap a notification to mark it read or view details.',
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        if (state.hasNextPage) ...[
          const SizedBox(height: AppSpacing.md),
          AppSecondaryButton(
            label: 'Load More',
            icon: Icons.expand_more,
            isLoading: state.isLoadingMore,
            onPressed: controller.loadMore,
          ),
        ],
      ],
    );
  }
}

class _NotificationInboxRow extends ConsumerWidget {
  const _NotificationInboxRow({
    required this.item,
    required this.isFirst,
    required this.isLast,
  });

  final NotificationItem item;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final accents = context.accentColors;
    final isUnread = !item.read;

    final (icon, iconColor) = switch (item.type) {
      'SADHANA_DEADLINE' => (
          Icons.lock_clock_outlined,
          accents.yellow.foreground,
        ),
      'OFFERING_ALERT' => (
          Icons.notifications_active_outlined,
          accents.blue.foreground,
        ),
      'SEVA_COMPLETION' => (
          Icons.task_alt_outlined,
          accents.green.foreground,
        ),
      'SEVA_REMINDER' => (
          Icons.volunteer_activism_outlined,
          accents.orange.foreground,
        ),
      _ => (Icons.info_outline_rounded, colorScheme.onSurfaceVariant),
    };

    return Semantics(
      button: true,
      label:
          '${isUnread ? 'Unread: ' : ''}${item.title}. ${item.mandatory ? 'Mandatory. ' : ''}${item.body}',
      child: InkWell(
        borderRadius: BorderRadius.vertical(
          top: isFirst ? const Radius.circular(AppRadius.card) : Radius.zero,
          bottom: isLast ? const Radius.circular(AppRadius.card) : Radius.zero,
        ),
        onTap: () async {
          if (isUnread) {
            await ref
                .read(notificationsControllerProvider.notifier)
                .markAsRead(item.id);
          }
          if (!context.mounted) return;
          _showNotificationSheet(context, item, icon, iconColor);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Compact unread gold dot slot (aligned consistently)
              SizedBox(
                width: 12,
                height: 38,
                child: Center(
                  child: isUnread
                      ? Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 4),
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 19, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight:
                                  isUnread ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _relativeAge(item.createdAt),
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showNotificationSheet(
    BuildContext context,
    NotificationItem item,
    IconData icon,
    Color iconColor,
  ) {
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 20, color: iconColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          AppDateTimeUtils.formatDateTimeIst(item.createdAt),
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                item.body,
                style: textTheme.bodyMedium?.copyWith(height: 1.45),
              ),
              const SizedBox(height: AppSpacing.md),
              AppSecondaryButton(
                label: 'Close',
                onPressed: () => Navigator.of(sheetCtx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpiritualEncouragementSection extends ConsumerWidget {
  const _SpiritualEncouragementSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spiritual = ref.watch(spiritualNotificationsControllerProvider);
    final textTheme = context.textTheme;
    final colorScheme = context.colorScheme;
    final accents = context.accentColors;
    final recent = spiritual.records.take(3).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xxs,
          children: [
            Text(
              'Spiritual Encouragement',
              style: textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.tune_outlined, size: 16),
              label: const Text('Settings'),
              onPressed: () =>
                  context.push(AppRoutes.spiritualNotificationSettingsPath),
            ),
          ],
        ),
        if (recent.isNotEmpty)
          Container(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                color: colorScheme.outlineVariant,
                width: 0.7,
              ),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: recent.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 0.6,
                indent: 62,
                color: colorScheme.outlineVariant,
              ),
              itemBuilder: (context, index) {
                final rec = recent[index];
                return InkWell(
                  borderRadius: BorderRadius.vertical(
                    top: index == 0
                        ? const Radius.circular(AppRadius.card)
                        : Radius.zero,
                    bottom: index == recent.length - 1
                        ? const Radius.circular(AppRadius.card)
                        : Radius.zero,
                  ),
                  onTap: () =>
                      context.push('/notifications/spiritual/${rec.id}'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: accents.purple.foreground
                                .withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.menu_book_outlined,
                            size: 18,
                            color: accents.purple.foreground,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rec.template.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                rec.scripture.shortRef,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
