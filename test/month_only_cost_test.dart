import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_meal_calculator/services/fixed_costs.dart';
import 'package:hostel_meal_calculator/services/hostel_settings.dart';
import 'package:hostel_meal_calculator/services/monthly_calculator.dart';

MemberCalculation _member(
  String id, {
  double exactBalance = 0,
  bool isFormer = false,
}) {
  return MemberCalculation(
    id: id,
    name: id,
    isFormer: isFormer,
    actualMeals: 0,
    mealNumber: 0,
    spending: 0,
    exactBalance: exactBalance,
    finalBalance: exactBalance.round(),
  );
}

MemberSettlement _of(List<MemberSettlement> settlements, String id) =>
    settlements.singleWhere((settlement) => settlement.id == id);

void main() {
  const broom = MonthOnlyCost(
    id: 'b1',
    memberId: 'rahim',
    memberName: 'Rahim',
    item: 'Broom',
    amount: 100,
    dateKey: '2026-11-20',
  );
  final members = [
    _member('adnan', exactBalance: 50),
    _member('rahim'),
    _member('karim'),
    _member('salam'),
    _member('jamil'),
  ];

  group('Extra Cost', () {
    test('is shared equally, and the payer gets it back', () {
      final settlements = FixedCostsCalculator.settle(
        members: members,
        rents: const {},
        bills: const [],
        monthOnly: const [broom],
      );

      // Five members, ৳20 each.
      expect(_of(settlements, 'adnan').monthOnly, 20);
      expect(_of(settlements, 'adnan').exactTotal, 30);
      // Rahim paid ৳100: ৳20 share, ৳80 back.
      expect(_of(settlements, 'rahim').monthOnly, -80);
      expect(_of(settlements, 'rahim').finalTotal, 80);

      // Nothing is counted twice: the shares add up to what was paid.
      final sum = settlements.fold<double>(0, (a, s) => a + s.monthOnly);
      expect(sum, closeTo(0, 0.001));
    });

    test('adds to rent and bills, which stay as they were', () {
      final settlements = FixedCostsCalculator.settle(
        members: members,
        rents: const {'adnan': 1000},
        bills: const [SharedBill(name: 'Wi-Fi', amount: 500)],
        monthOnly: const [broom],
      );

      expect(_of(settlements, 'adnan').billShare, 100);
      expect(_of(settlements, 'adnan').fixedTotal, 1000 + 100 + 20);
      expect(_of(settlements, 'rahim').fixedTotal, 100 + 20 - 100);
    });

    test('former members get no share', () {
      final settlements = FixedCostsCalculator.settle(
        members: [...members, _member('gone', isFormer: true)],
        rents: const {},
        bills: const [],
        monthOnly: const [broom],
      );

      expect(_of(settlements, 'gone').monthOnly, 0);
      expect(_of(settlements, 'adnan').monthOnly, 20);
    });

    test('without any, rent and bills work as before', () {
      final settlements = FixedCostsCalculator.settle(
        members: members,
        rents: const {'adnan': 1000},
        bills: const [],
      );
      expect(_of(settlements, 'adnan').fixedTotal, 1000);
      expect(_of(settlements, 'adnan').paid, 0);
    });

    test('is read from its month, oldest first, ignoring bad entries', () {
      final read = MonthOnlyCost.fromSettings({
        MonthOnlyCost.field: {
          'b2': {
            'memberId': 'karim',
            'memberName': 'Karim',
            'item': 'Light',
            'amount': 250,
            'dateKey': '2026-11-25',
          },
          'b1': broom.toData(),
          'bad': {'item': 'Nothing', 'amount': 0, 'memberId': 'x'},
          'no payer': {'item': 'Soap', 'amount': 30},
        },
      });

      expect(read.map((cost) => cost.item), ['Broom', 'Light']);
      expect(read.last.amount, 250);
    });

    test('never carries into the next month', () {
      final next = FixedCostsCalculator.resolve({
        '2026-11': {
          'rents': {'adnan': 1000},
          MonthOnlyCost.field: {'b1': broom.toData()},
        },
      }, '2026-12');

      // Rent carries on as always...
      expect(next!.rents['adnan'], 1000);
      // ...but December's own settings have no Only for This Month.
      expect(MonthOnlyCost.fromSettings(null), isEmpty);
    });
  });

  group('Rental Cost and Extra Cost switches', () {
    const month = '2026-11';
    HostelSettings read(Map<String, dynamic> options) =>
        HostelSettings.fromGroupData({'options': options});

    test('Extra Cost stays on where the old single switch was on', () {
      final options = read({
        'fixedCostsChanges': {'2026-10': true},
      }).balanceOptions;

      expect(options.usesFixedCosts(month), isTrue);
      expect(options.usesExtraCost(month), isTrue);
    });

    test('each is switched without the other', () {
      const start = BalanceOptions();
      final rental = start.withFixedCosts(true, month);
      expect(rental.usesFixedCosts(month), isTrue);
      expect(rental.usesExtraCost(month), isFalse);

      final extra = start.withExtraCost(true, month);
      expect(extra.usesFixedCosts(month), isFalse);
      expect(extra.usesExtraCost(month), isTrue);

      final both = extra.withFixedCosts(true, month);
      expect(both.usesFixedCosts(month), isTrue);
      expect(both.usesExtraCost(month), isTrue);
    });

    test('turning one off leaves the other and earlier months', () {
      final old = read({
        'fixedCostsChanges': {'2026-10': true},
      }).balanceOptions;

      final noRental = old.withFixedCosts(false, month);
      expect(noRental.usesFixedCosts(month), isFalse);
      expect(noRental.usesExtraCost(month), isTrue);
      expect(noRental.usesFixedCosts('2026-10'), isTrue);

      final noExtra = old.withExtraCost(false, month);
      expect(noExtra.usesExtraCost(month), isFalse);
      expect(noExtra.usesFixedCosts(month), isTrue);
      expect(noExtra.usesExtraCost('2026-10'), isTrue);
    });

    test('the choice is saved and read back', () {
      final saved = HostelSettings(
        balanceOptions: const BalanceOptions().withFixedCosts(true, month),
      ).optionsMap();
      final options = read(saved).balanceOptions;

      expect(options.usesFixedCosts(month), isTrue);
      expect(options.usesExtraCost(month), isFalse);
    });
  });

  group('switches recorded in Accountability', () {
    const month = '2026-11';
    const before = HostelSettings();
    final options = before.balanceOptions;

    List<(String, bool)> changes(BalanceOptions after) =>
        HostelSettingsService.recordedChanges(
          before,
          before.copyWith(balanceOptions: after),
          month,
        );

    test('those that change balances are recorded', () {
      expect(changes(options.withMinimumMeals(false, month)), [
        ('Min Meals', false),
      ]);
      expect(changes(options.withShopDue(false, month)), [('Shop Due', false)]);
      expect(changes(options.withFixedCosts(true, month)), [
        ('Rental Cost', true),
      ]);
      expect(changes(options.withExtraCost(true, month)), [
        ('Extra Cost', true),
      ]);
    });

    test('those that only show or hide something are not', () {
      for (final after in [
        options.withMonthTrend(false),
        options.withBestManager(false),
        options.withMealPlusFixed(true),
        options.withInitialShare(false),
      ]) {
        expect(changes(after), isEmpty);
      }
    });

    test('permissions are not', () {
      for (final after in [
        before.copyWith(membersCanEdit: false),
        before.copyWith(membersCanAddMeals: false),
        before.copyWith(membersCanAddExpenses: false),
      ]) {
        expect(
          HostelSettingsService.recordedChanges(before, after, month),
          isEmpty,
        );
      }
    });
  });
}
