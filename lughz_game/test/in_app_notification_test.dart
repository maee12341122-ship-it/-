import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lughz/src/services/in_app_notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    InAppNotificationService.unreadCountNotifier.value = 0;
  });

  test('local inbox counts unread items and marks them as read', () async {
    await InAppNotificationService.add(
      id: 'test:one',
      title: 'أحسنت',
      body: 'أكملت مرحلة جديدة',
    );

    expect(await InAppNotificationService.unreadCount(), 1);
    expect(InAppNotificationService.unreadCountNotifier.value, 1);
    await InAppNotificationService.markRead('test:one');
    expect(await InAppNotificationService.unreadCount(), 0);
    expect(InAppNotificationService.unreadCountNotifier.value, 0);
  });

  test('adding the same event twice does not duplicate it', () async {
    for (var i = 0; i < 2; i++) {
      await InAppNotificationService.add(
        id: 'level:L001',
        title: 'أحسنت',
        body: 'مرحلة مكتملة',
      );
    }

    expect((await InAppNotificationService.all()).length, 1);
  });


  test('inbox content is isolated between player accounts', () async {
    await InAppNotificationService.add(
      id: 'achievement:first_step',
      title: 'شارة اللاعب الأول',
      body: 'تم فتح الإنجاز.',
      scope: 'player_a',
    );
    await InAppNotificationService.add(
      id: 'achievement:star_collector',
      title: 'شارة اللاعب الثاني',
      body: 'تم فتح إنجاز مختلف.',
      scope: 'player_b',
    );

    final a = await InAppNotificationService.all(scope: 'player_a');
    final b = await InAppNotificationService.all(scope: 'player_b');
    expect(a.map((item) => item['id']), ['achievement:first_step']);
    expect(b.map((item) => item['id']), ['achievement:star_collector']);

    await InAppNotificationService.markAllRead(scope: 'player_b');
    expect(await InAppNotificationService.unreadCount(scope: 'player_b'), 0);
    expect(await InAppNotificationService.unreadCount(scope: 'player_a'), 1);
  });

  test('legacy unscoped inbox is preserved for guests only', () async {
    const legacy = [
      {
        'id': 'legacy:one',
        'title': 'رسالة قديمة',
        'body': 'تبقى محفوظة لحساب الضيف.',
        'read': false,
        'createdAt': '2026-12-31T00:00:00Z',
      }
    ];
    SharedPreferences.setMockInitialValues({
      'lughz_in_app_notifications_v1': jsonEncode(legacy),
    });

    final guest = await InAppNotificationService.all(scope: 'guest_device');
    final signedIn = await InAppNotificationService.all(scope: 'player_a');
    expect(guest, hasLength(1));
    expect(guest.single['id'], 'legacy:one');
    expect(signedIn, isEmpty);

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString('lughz_in_app_notifications_v1'),
      isNotNull,
      reason: 'Legacy data is preserved, not deleted.',
    );
  });

  test('new achievement notifications are idempotent per player', () async {
    for (var i = 0; i < 2; i++) {
      await InAppNotificationService.add(
        id: 'achievement:journey_bronze',
        title: 'رحلة برونزية',
        body: 'وصلت إلى عشر مراحل.',
        scope: 'player_a',
      );
    }
    expect(
      (await InAppNotificationService.all(scope: 'player_a')).length,
      1,
    );
  });

  test('mark all read clears the unread count', () async {
    await InAppNotificationService.add(
      id: 'test:one',
      title: 'الإنجاز الأول',
      body: 'تقدم جيد',
    );
    await InAppNotificationService.add(
      id: 'test:two',
      title: 'الإنجاز الثاني',
      body: 'واصل التقدم',
    );

    await InAppNotificationService.markAllRead();
    expect(await InAppNotificationService.unreadCount(), 0);
    expect(InAppNotificationService.unreadCountNotifier.value, 0);
  });
}
