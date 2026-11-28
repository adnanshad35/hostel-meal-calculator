import 'meal_plan.dart';
import 'monthly_calculator.dart';

/// When a day's meals start to count in the totals, the meal rate and
/// the balances.
///
/// Earlier days count in full. Today's lunch counts from [lunchHour]
/// and today's dinner from [dinnerHour]; before then they are still
/// only planned, and can be changed. Later days do not count yet.
/// Nothing saved changes: the meals are only left out of the sums.
class MealTimes {
  MealTimes._();

  /// 11:00 AM and 3:00 PM, on the phone's clock.
  static const int lunchHour = 11;
  static const int dinnerHour = 15;

  /// "From 11 AM" and "From 3 PM".
  static const String lunchFrom = 'From 11 AM';
  static const String dinnerFrom = 'From 3 PM';

  static bool lunchCountsToday(DateTime now) => now.hour >= lunchHour;
  static bool dinnerCountsToday(DateTime now) => now.hour >= dinnerHour;

  /// True when the lunch of [dateKey] (`YYYY-MM-DD`) counts at [now].
  static bool lunchCounts(String dateKey, DateTime now) =>
      _counts(dateKey, now, lunchCountsToday(now));

  /// True when the dinner of [dateKey] counts at [now].
  static bool dinnerCounts(String dateKey, DateTime now) =>
      _counts(dateKey, now, dinnerCountsToday(now));

  static bool _counts(String dateKey, DateTime now, bool countsToday) {
    final order = dateKey.compareTo(MealPlans.dateKey(now));
    return order < 0 || (order == 0 && countsToday);
  }

  /// [meals] as they count at [now]: a lunch or dinner that has not
  /// come yet counts as zero. A record whose day is unknown counts as
  /// it is.
  static List<MealRecord> countedAt(Iterable<MealRecord> meals, DateTime now) {
    final todayKey = MealPlans.dateKey(now);
    final lunchToday = lunchCountsToday(now);
    final dinnerToday = dinnerCountsToday(now);

    return [
      for (final meal in meals)
        _counted(meal, _dateKeyOf(meal), todayKey, lunchToday, dinnerToday),
    ];
  }

  static MealRecord _counted(
    MealRecord meal,
    String? dateKey,
    String todayKey,
    bool lunchToday,
    bool dinnerToday,
  ) {
    if (dateKey == null) return meal;

    final order = dateKey.compareTo(todayKey);
    if (order < 0) return meal;

    final lunch = order == 0 && lunchToday ? meal.lunch : 0.0;
    final dinner = order == 0 && dinnerToday ? meal.dinner : 0.0;
    if (lunch == meal.lunch && dinner == meal.dinner) return meal;

    return MealRecord(
      id: meal.id,
      userId: meal.userId,
      userName: meal.userName,
      monthKey: meal.monthKey,
      dateKey: meal.dateKey,
      lunch: lunch,
      dinner: dinner,
      isAutomatic: meal.isAutomatic,
    );
  }

  static String? _dateKeyOf(MealRecord meal) {
    final saved = meal.dateKey;
    if (saved != null && saved.isNotEmpty) return saved;

    return RegExp(r'_(\d{4}-\d{2}-\d{2})$').firstMatch(meal.id)?.group(1);
  }
}
