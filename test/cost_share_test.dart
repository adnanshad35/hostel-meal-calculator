import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_meal_calculator/services/fixed_costs.dart';
import 'package:hostel_meal_calculator/services/monthly_calculator.dart';

MemberCalculation _member(String id, {bool isFormer = false}) {
  return MemberCalculation(
    id: id,
    name: id,
    isFormer: isFormer,
    actualMeals: 0,
    mealNumber: 0,
    spending: 0,
  );
}

void main() {
  const broom = MonthOnlyCost(
    id: 'b1',
    memberId: 'rahim',
    memberName: 'Rahim',
    item: 'Broom',
    amount: 150,
    dateKey: '2026-11-20',
  );
  final members = [_member('adnan'), _member('rahim'), _member('karim')];
  const bills = [SharedBill(name: 'Wi-Fi', amount: 900)];
  const rents = {'adnan': 1000.0, 'karim': 2000.0};

  MemberSettlement of(List<MemberSettlement> all, String id) =>
      all.singleWhere((settlement) => settlement.id == id);

  double extraSum(List<MemberSettlement> all) =>
      all.fold(0, (total, settlement) => total + settlement.monthOnly);

  group('Who Shares', () {
    test('with nobody turned off, everyone shares', () {
      final all = FixedCostsCalculator.settle(
        members: members,
        rents: rents,
        bills: bills,
        monthOnly: const [broom],
      );

      expect(of(all, 'karim').rentalTotal, 2300);
      expect(of(all, 'karim').monthOnlyShare, 50);
      expect(of(all, 'karim').rentalOff, isFalse);
      expect(of(all, 'karim').extraOff, isFalse);
    });

    test('Extra off: the others share it, rental unchanged', () {
      final all = FixedCostsCalculator.settle(
        members: members,
        rents: rents,
        bills: bills,
        monthOnly: const [broom],
        extraOff: const {'karim'},
      );

      expect(of(all, 'karim').monthOnly, 0);
      expect(of(all, 'karim').extraOff, isTrue);
      expect(of(all, 'karim').rentalTotal, 2300);
      expect(of(all, 'adnan').monthOnlyShare, 75);
      expect(extraSum(all), closeTo(0, 0.001));
    });

    test('Rental off: no rent or bills, extra unchanged', () {
      final all = FixedCostsCalculator.settle(
        members: members,
        rents: rents,
        bills: bills,
        monthOnly: const [broom],
        rentalOff: const {'karim'},
      );

      expect(of(all, 'karim').rentalTotal, 0);
      expect(of(all, 'karim').monthOnlyShare, 50);
      expect(of(all, 'adnan').billShare, 450);
      expect(
        FixedCostsCalculator.billShare(
          members: members,
          bills: bills,
          off: const {'karim'},
        ),
        450,
      );
    });

    test('a payer who is turned off still gets the money back', () {
      final all = FixedCostsCalculator.settle(
        members: members,
        rents: const {},
        bills: const [],
        monthOnly: const [broom],
        extraOff: const {'rahim'},
      );

      expect(of(all, 'rahim').monthOnly, -150);
      expect(extraSum(all), closeTo(0, 0.001));
    });

    test('a payer who left the calculation still gets the money back', () {
      final all = FixedCostsCalculator.settle(
        members: [_member('adnan'), _member('karim')],
        rents: const {},
        bills: const [],
        monthOnly: const [broom],
      );

      expect(of(all, 'rahim').name, 'Rahim');
      expect(of(all, 'rahim').monthOnly, -150);
      expect(of(all, 'rahim').finalTotal, 150);
      expect(extraSum(all), closeTo(0, 0.001));
    });

    test('with nobody to share, nothing is credited', () {
      final all = FixedCostsCalculator.settle(
        members: members,
        rents: const {},
        bills: const [],
        monthOnly: const [broom],
        extraOff: const {'adnan', 'rahim', 'karim'},
      );

      expect(extraSum(all), 0);
    });

    test('Rental stays as set in later months, Extra does not', () {
      final saved = <String, Map<String, dynamic>>{
        '2026-11': {
          'rentalExcluded': ['karim'],
          'extraExcluded': ['karim'],
        },
        '2027-01': {'rentalExcluded': <String>[]},
      };

      Set<String> off(String month, CostType cost) =>
          CostExclusions.of(saved, month, cost);

      expect(off('2026-10', CostType.rental), isEmpty);
      expect(off('2026-12', CostType.rental), {'karim'});
      expect(off('2027-02', CostType.rental), isEmpty);
      expect(off('2026-11', CostType.extra), {'karim'});
      expect(off('2026-12', CostType.extra), isEmpty);
    });
  });
}
