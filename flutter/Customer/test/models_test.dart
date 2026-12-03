import 'package:flutter_test/flutter_test.dart';

import 'package:aurexsafe_customer/features/account/models/account_model.dart';
import 'package:aurexsafe_customer/features/auth/models/auth_user.dart';
import 'package:aurexsafe_customer/features/complaints/models/complaint_model.dart';
import 'package:aurexsafe_customer/features/notifications/models/notification_model.dart';

void main() {
  group('ComplaintModel', () {
    test('parses the timeline, type label and related reference', () {
      final model = ComplaintModel.fromJson({
        'id': 7,
        'ticket_number': 'CMP-1',
        'complaint_type': 'delivery',
        'complaint_type_label': 'تأخر في التوصيل',
        'title': 'تأخر التوصيل',
        'description': 'وصف',
        'status': 'under_review',
        'status_label': 'قيد المراجعة',
        'order_id': 21,
        'order_number': 'ORD-2026-1',
        'preferred_contact': 'phone',
        'created_at': '2026-11-22T10:00:00Z',
        'updates': [
          {
            'id': 1,
            'status': 'pending',
            'status_label': 'قيد الانتظار',
            'note': 'تم الاستلام',
            'actor_type': 'system',
            'created_at': '2026-11-22T10:00:00Z',
          },
          {
            'id': 2,
            'status': 'under_review',
            'status_label': 'قيد المراجعة',
            'actor_type': 'admin',
            'created_at': '2026-11-22T11:00:00Z',
          },
        ],
      });

      expect(model.ticketNumber, 'CMP-1');
      expect(model.typeLabel, 'تأخر في التوصيل');
      expect(model.relatedReference, 'ORD-2026-1');
      expect(model.updates, hasLength(2));
      expect(model.updates.last.isAdmin, isTrue);
      expect(model.isClosed, isFalse);
      expect(model.preferredContact, 'phone');
    });

    test('tolerates missing optional fields', () {
      final model = ComplaintModel.fromJson({
        'id': '3',
        'ticket_number': 'CMP-3',
        'complaint_type': 'unknown-type',
        'title': 'عنوان',
        'description': 'وصف',
        'status': 'resolved',
        'status_label': 'تم الحل',
      });

      expect(model.id, 3);
      expect(model.updates, isEmpty);
      expect(model.isClosed, isTrue);
      expect(model.relatedReference, isEmpty);
      expect(model.typeLabel, 'شكوى أخرى');
    });
  });

  group('NotificationModel', () {
    test('maps reference fields and markRead', () {
      final model = NotificationModel.fromJson({
        'id': 11,
        'title': 'تحديث الطلب',
        'body': 'تم شحن طلبك',
        'type': 'order',
        'is_read': false,
        'reference_type': 'order',
        'reference_id': 45,
        'created_at': '2026-11-22T09:00:00Z',
      });

      expect(model.referenceType, 'order');
      expect(model.referenceId, 45);
      expect(model.isRead, isFalse);
      expect(model.markRead().isRead, isTrue);
      expect(model.markRead().id, 11);
    });
  });

  group('AuthUser + settings', () {
    test('exposes verification flags', () {
      final user = AuthUser.fromJson({
        'id': 1,
        'name': 'A',
        'email': 'a@b.test',
        'role': 'customer',
        'status': 'active',
        'phone': '771234567',
        'email_verified_at': '2026-11-22T09:00:00Z',
        'phone_verified_at': null,
      });

      expect(user.isEmailVerified, isTrue);
      expect(user.isPhoneVerified, isFalse);
    });

    test('settings default to safe notification behaviour', () {
      final settings = UserSettingsModel.fromJson({'id': 1, 'theme': 'dark', 'font_size': 'large'});
      expect(settings.theme, 'dark');
      expect(settings.fontSize, 'large');
      expect(settings.notificationMarketing, isFalse);
      expect(settings.notificationsEnabled, isTrue);
    });

    test('session model labels platforms', () {
      final session = AccountSessionModel.fromJson({
        'id': 2,
        'device_name': 'Pixel',
        'platform': 'android',
        'is_current': true,
      });
      expect(session.platformLabel, 'Android');
      expect(session.isCurrent, isTrue);
    });
  });
}
