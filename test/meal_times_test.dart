import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_meal_calculator/services/meal_times.dart';
import 'package:hostel_meal_calculator/services/monthly_calculator.dart';

MealRecord _meal(String dateKey, {double lunch = 1, double dinner = 1}) {
  return MealRecord(
    id: 'rahim_$dateKey',
    userId: 'rahim',
    dateKey: dateKey,
    lunch: lunch,
    dinner: dinner,
  );
}

double _total(List<MealRecord> meals) =>
    meals.fold(0, (sum, meal) => sum + meal.lunch + meal.dinner);

void main() {
  final meals = [
    _meal('2026-11-27'),
    _meal('2026-11-28', lunch: 2, dinner: 1),
    _meal('2026-11-29'),
  ];

  test('before 11 AM, nothing of today counts', () {
    final counted = MealTimes.countedAt(meals, DateTime(2026, 11, 28, 0, 1));
    expect(_total(counted), 2);

    final late = MealTimes.countedAt(meals, DateTime(2026, 11, 28, 10, 59));
    expect(late[1].lunch, 0);
    expect(late[1].dinner, 0);
  });

  test('from 11 AM, today\'s lunch counts', () {
    final counted = MealTimes.countedAt(meals, DateTime(2026, 11, 28, 11));
    expect(counted[1].lunch, 2);
    expect(counted[1].dinner, 0);

    final late = MealTimes.countedAt(meals, DateTime(2026, 11, 28, 14, 59));
    expect(late[1].dinner, 0);
  });

  test('from 3 PM, today\'s dinner counts too', () {
    final counted = MealTimes.countedAt(meals, DateTime(2026, 11, 28, 15));
    expect(counted[1].lunch, 2);
    expect(counted[1].dinner, 1);
  });

  test('earlier days always count, later days never yet', () {
    final counted = MealTimes.countedAt(meals, DateTime(2026, 11, 28, 23));
    expect(counted[0].lunch + counted[0].dinner, 2);
    expect(counted[2].lunch + counted[2].dinner, 0);
  });

  test('a record without a known day counts as it is', () {
    const unknown = MealRecord(id: 'odd', userId: 'rahim', lunch: 1);
    final counted = MealTimes.countedAt([unknown], DateTime(2026, 11, 28, 1));
    expect(counted.single.lunch, 1);
  });

  test('the saved record is not changed', () {
    MealTimes.countedAt(meals, DateTime(2026, 11, 28, 1));
    expect(meals[1].lunch, 2);
  });

  test('single meal checks', () {
    final now = DateTime(2026, 11, 28, 12);
    expect(MealTimes.lunchCounts('2026-11-28', now), isTrue);
    expect(MealTimes.dinnerCounts('2026-11-28', now), isFalse);
    expect(MealTimes.dinnerCounts('2026-11-27', now), isTrue);
    expect(MealTimes.lunchCounts('2026-11-29', now), isFalse);
  });
}
