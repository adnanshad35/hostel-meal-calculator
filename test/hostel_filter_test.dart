import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_meal_calculator/services/subscription_service.dart';
import 'package:hostel_meal_calculator/services/super_admin_service.dart';

void main() {
  final now = DateTime(2026, 11, 29, 12);

  HostelSubscription period(int days, {bool editingDisabled = false}) =>
      HostelSubscription(
        periodStart: now.subtract(const Duration(days: 1)),
        days: days + 1,
        editingDisabled: editingDisabled,
      );

  List<HostelFilter> filtersOf(HostelSubscription subscription) => [
    for (final filter in HostelFilter.values)
      if (filter.matches(subscription, now)) filter,
  ];

  test('a long period is active, not ending soon', () {
    expect(filtersOf(period(200)), [HostelFilter.all, HostelFilter.active]);
  });

  test('thirty days or fewer is ending soon', () {
    expect(filtersOf(period(30)), contains(HostelFilter.endingSoon));
    expect(filtersOf(period(1)), contains(HostelFilter.endingSoon));
    expect(filtersOf(period(31)), isNot(contains(HostelFilter.endingSoon)));
  });

  test('ended, switched off or never activated is read-only', () {
    for (final subscription in [
      period(0),
      period(200, editingDisabled: true),
      const HostelSubscription.none(),
    ]) {
      expect(filtersOf(subscription), [
        HostelFilter.all,
        HostelFilter.readOnly,
      ]);
    }
  });
}
