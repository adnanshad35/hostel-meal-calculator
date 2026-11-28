import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_meal_calculator/services/meal_edit_access.dart';

final _now = DateTime(2026, 11, 28, 15);
final _today = DateTime(2026, 11, 28);
final _yesterday = DateTime(2026, 11, 27);
final _tomorrow = DateTime(2026, 11, 29);
final _firstOpenDay = DateTime(2026, 11);

Map<String, dynamic> _group({
  bool? membersCanEdit,
  Map<String, dynamic>? grants,
}) {
  return {
    'admins': ['admin'],
    if (membersCanEdit != null) 'settings': {'membersCanEdit': membersCanEdit},
    MealEditAccess.field: ?grants,
  };
}

void main() {
  group('with Edit Their Entries on', () {
    test('a member can edit any day, as before', () {
      final access = MealEditAccess.of(_group(), 'rahim');

      expect(access.canEditDay(_yesterday, _now), isTrue);
      expect(access.canEditDay(DateTime(2026, 11, 1), _now), isTrue);
      expect(access.firstDay(_firstOpenDay, _now), _firstOpenDay);
    });

    test('a hostel that never saved the switch counts as on', () {
      final access = MealEditAccess.of({'admins': <String>[]}, 'rahim');
      expect(access.canEditDay(_yesterday, _now), isTrue);
    });
  });

  group('with Edit Their Entries off', () {
    final access = MealEditAccess.of(_group(membersCanEdit: false), 'rahim');

    test('a member can edit today and later only', () {
      expect(access.canEditDay(_today, _now), isTrue);
      expect(access.canEditDay(_tomorrow, _now), isTrue);
      expect(access.canEditDay(_yesterday, _now), isFalse);
      expect(access.firstDay(_firstOpenDay, _now), _today);
    });

    test('an admin can still edit any day', () {
      final admin = MealEditAccess.of(_group(membersCanEdit: false), 'admin');
      expect(admin.canEditDay(_yesterday, _now), isTrue);
    });

    test('a member an admin allowed can edit past days until it ends', () {
      final allowed = MealEditAccess.of(
        _group(
          membersCanEdit: false,
          grants: {'rahim': Timestamp.fromDate(DateTime(2026, 11, 29, 10))},
        ),
        'rahim',
      );

      expect(allowed.canEditDay(_yesterday, _now), isTrue);
      expect(allowed.firstDay(_firstOpenDay, _now), _firstOpenDay);
      // The next day, after it ends.
      expect(
        allowed.canEditDay(_yesterday, DateTime(2026, 11, 29, 11)),
        isFalse,
      );
    });

    test('a permission for someone else does not count', () {
      final other = MealEditAccess.of(
        _group(
          membersCanEdit: false,
          grants: {'karim': Timestamp.fromDate(DateTime(2026, 11, 29))},
        ),
        'rahim',
      );
      expect(other.canEditDay(_yesterday, _now), isFalse);
    });

    test('early in the month, last month stays closed to members', () {
      final early = DateTime(2026, 12, 3);
      expect(access.firstDay(DateTime(2026, 11), early), DateTime(2026, 12, 3));
      expect(access.canEditDay(DateTime(2026, 11, 30), early), isFalse);
    });
  });

  test('a hostel that cannot be read allows everything', () {
    expect(MealEditAccess.open.canEditDay(_yesterday, _now), isTrue);
  });
}
