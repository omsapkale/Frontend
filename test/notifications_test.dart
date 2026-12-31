import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadhna_tracker/core/session/session_controller.dart';
import 'package:sadhna_tracker/core/theme/app_theme.dart';
import 'package:sadhna_tracker/features/notifications/data/mock_notification_repository.dart';
import 'package:sadhna_tracker/features/notifications/data/notification_dtos.dart';
import 'package:sadhna_tracker/features/notifications/data/notification_repository.dart';
import 'package:sadhna_tracker/features/notifications/domain/notification_models.dart';
import 'package:sadhna_tracker/features/notifications/presentation/notifications_screen.dart';

void main() {
  group('MockNotificationRepository rules', () {
    late MockNotificationRepository repo;

    setUp(() {
      repo = MockNotificationRepository(simulatedDelay: Duration.zero);
    });

    test('paginates, tracks unread count, marks read/all, handles FCM token',
        () async {
      final page0 = await repo.fetchNotifications(page: 0, size: 2);
      expect(page0, isA<NotificationSuccess<NotificationPage>>());
      final p0 = (page0 as NotificationSuccess<NotificationPage>).value;
      expect(p0.items.length, 2);
      expect(p0.meta.hasNextPage, isTrue);

      final count0 = await repo.fetchUnreadCount();
      expect((count0 as NotificationSuccess<int>).value, 3);

      final readOne = await repo.markAsRead('notif-1');
      expect((readOne as NotificationSuccess<NotificationItem>).value.read, isTrue);
      final count1 = await repo.fetchUnreadCount();
      expect((count1 as NotificationSuccess<int>).value, 2);

      await repo.markAllAsRead();
      final count2 = await repo.fetchUnreadCount();
      expect((count2 as NotificationSuccess<int>).value, 0);

      final reg = await repo.registerFcmToken(
        const FcmTokenRequestDto(
          token: 'fcm-abc',
          platform: DevicePlatform.android,
        ),
      );
      expect(reg, isA<NotificationSuccess<void>>());

      final del = await repo.deleteFcmToken(
        const FcmTokenDeleteRequestDto(token: 'fcm-abc'),
      );
      expect(del, isA<NotificationSuccess<void>>());
    });

    test('prunes daily alerts older than 48h while keeping decisions up to 30d',
        () async {
      final baseTime = DateTime.utc(2026, 12, 31, 12, 0);
      var currentTime = baseTime;
      final timedRepo = MockNotificationRepository(
        simulatedDelay: Duration.zero,
        clock: () => currentTime,
      );

      // Initially notif-5 (6-day-old SADHANA_DEADLINE) is pruned immediately.
      final initial = await timedRepo.fetchNotifications(page: 0, size: 20);
      final initialIds = (initial as NotificationSuccess<NotificationPage>)
          .value
          .items
          .map((n) => n.id)
          .toList();
      expect(initialIds, isNot(contains('notif-5')));
      expect(initialIds, contains('notif-3'));

      // Advance 50 hours -> daily alerts (notif-1, notif-2, notif-4) expire,
      // while SEVA_COMPLETION (notif-3) is retained for 30 days.
      currentTime = baseTime.add(const Duration(hours: 50));
      final later = await timedRepo.fetchNotifications(page: 0, size: 20);
      final laterIds = (later as NotificationSuccess<NotificationPage>)
          .value
          .items
          .map((n) => n.id)
          .toList();
      expect(laterIds, <String>['notif-3']);
      final unread = await timedRepo.fetchUnreadCount();
      expect((unread as NotificationSuccess<int>).value, 1);

      // Advance past 30 days -> notif-3 expires too.
      currentTime = baseTime.add(const Duration(days: 31));
      final expired = await timedRepo.fetchNotifications(page: 0, size: 20);
      expect(
        (expired as NotificationSuccess<NotificationPage>).value.items,
        isEmpty,
      );
    });
  });

  group('NotificationsScreen widget checks', () {
    testWidgets(
      'syncs live unread badge on tap and Mark all with zero overflow on 320 dp',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final container = ProviderContainer(
          overrides: [
            notificationRepositoryProvider.overrideWithValue(
              MockNotificationRepository(simulatedDelay: Duration.zero),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(sessionControllerProvider.notifier).useMockDevotee();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.light,
              home: const MediaQuery(
                data: MediaQueryData(
                  size: Size(320, 740),
                  textScaler: TextScaler.linear(2.0),
                ),
                child: NotificationsScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Unread (3)'), findsOneWidget);
        expect(container.read(unreadNotificationsCountProvider), 3);

        // Tap first unread notification -> badge drops to 2 and detail sheet opens
        await tester.tap(find.text('Sadhana Week Lock Reminder'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(find.text('Unread (2)'), findsOneWidget);
        expect(container.read(unreadNotificationsCountProvider), 2);

        // Switch to Read tab -> shows the notification we just opened
        await tester.tap(find.widgetWithText(InkWell, 'Read'));
        await tester.pumpAndSettle();
        expect(find.text('Sadhana Week Lock Reminder'), findsOneWidget);

        // Tap Mark all -> badge drops to 0
        await tester.tap(find.text('Mark all'));
        await tester.pumpAndSettle();
        expect(container.read(unreadNotificationsCountProvider), 0);
        expect(find.text('Mark all'), findsNothing);

        expect(tester.takeException(), isNull);
      },
    );
  });
}
