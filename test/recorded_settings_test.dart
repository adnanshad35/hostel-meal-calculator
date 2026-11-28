import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_meal_calculator/services/hostel_settings.dart';

void main() {
  const month = '2026-11';
  const before = HostelSettings();

  List<(String, bool)> changes(HostelSettings after) =>
      HostelSettingsService.recordedChanges(before, after, month);

  test('member permissions are recorded', () {
    expect(changes(before.copyWith(membersCanEdit: false)), [
      ('Edit Their Entries', false),
    ]);
    expect(changes(before.copyWith(membersCanAddMeals: false)), [
      ('Add Meals', false),
    ]);
    expect(changes(before.copyWith(membersCanAddExpenses: false)), [
      ('Add Expenses', false),
    ]);
  });

  test('options that change the figures are recorded', () {
    final options = before.balanceOptions;

    expect(
      changes(
        before.copyWith(balanceOptions: options.withMinimumMeals(false, month)),
      ),
      [('Min Meals', false)],
    );
    expect(
      changes(
        before.copyWith(balanceOptions: options.withShopDue(false, month)),
      ),
      [('Shop Due', false)],
    );
    // Fixed Costs starts off, so turning it on is the change.
    expect(
      changes(
        before.copyWith(balanceOptions: options.withFixedCosts(true, month)),
      ),
      [('Fixed Costs', true)],
    );
  });

  test('display options are not recorded', () {
    final options = before.balanceOptions;

    for (final after in [
      options.withMonthTrend(false),
      options.withBestManager(false),
      options.withMealPlusFixed(true),
      // Shares already added count either way.
      options.withInitialShare(false),
    ]) {
      expect(changes(before.copyWith(balanceOptions: after)), isEmpty);
    }
  });

  test('saving without a change records nothing', () {
    expect(changes(before), isEmpty);
  });
}
