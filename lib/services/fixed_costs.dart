import 'monthly_calculator.dart';

/// A monthly bill shared equally by the members, such as Wi-Fi,
/// electricity, or the chef's salary.
class SharedBill {
  const SharedBill({required this.name, required this.amount});

  final String name;
  final double amount;

  Map<String, dynamic> toData() => {'name': name, 'amount': amount};
}

/// Something bought for the hostel for one month only, such as a broom
/// or a bathroom light, and the member who paid for it.
///
/// Saved in its month's settings under [field], so it never carries on
/// to the next month. Its amount is shared equally by the current
/// members, like a bill, and the member who paid gets it back. It is
/// never an expense, so it never changes the meal rate.
class MonthOnlyCost {
  const MonthOnlyCost({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.item,
    required this.amount,
    required this.dateKey,
  });

  /// The month settings field, as `{id: {memberId, memberName, item,
  /// amount, dateKey}}`.
  static const String field = 'monthOnlyCosts';

  final String id;

  /// Who paid for it.
  final String memberId;
  final String memberName;

  /// What it was for, such as "Broom".
  final String item;
  final double amount;

  /// The day it was added, as `YYYY-MM-DD`.
  final String dateKey;

  Map<String, dynamic> toData() => {
    'memberId': memberId,
    'memberName': memberName,
    'item': item,
    'amount': amount,
    'dateKey': dateKey,
  };

  /// The month's entries in [settings], oldest first, ignoring
  /// malformed ones.
  static List<MonthOnlyCost> fromSettings(Map<String, dynamic>? settings) {
    final saved = settings?[field];
    if (saved is! Map) return const [];

    final costs = <MonthOnlyCost>[];
    saved.forEach((id, value) {
      if (id is! String || value is! Map) return;

      final amount = value['amount'];
      final memberId = value['memberId'];
      if (amount is! num || amount <= 0 || memberId is! String) return;

      costs.add(
        MonthOnlyCost(
          id: id,
          memberId: memberId,
          memberName: value['memberName'] as String? ?? 'Member',
          item: (value['item'] as String? ?? '').trim(),
          amount: amount.toDouble(),
          dateKey: value['dateKey'] as String? ?? '',
        ),
      );
    });

    costs.sort((a, b) {
      final byDay = a.dateKey.compareTo(b.dateKey);
      return byDay != 0 ? byDay : a.id.compareTo(b.id);
    });
    return costs;
  }
}

/// The two costs a member can be left out of.
enum CostType {
  rental('Rental Cost', 'Rental', 'rentalExcluded'),
  extra('Extra Cost', 'Extra', 'extraExcluded');

  const CostType(this.title, this.shortTitle, this.excludedField);

  final String title;
  final String shortTitle;

  /// The month settings field listing who does not share it.
  final String excludedField;
}

/// Who an admin left out of a cost. Everyone shares it until then.
class CostExclusions {
  CostExclusions._();

  static Set<String> read(Object? data) =>
      data is List ? data.whereType<String>().toSet() : <String>{};

  /// Who is left out of [cost] in [monthKey]. Rental Cost repeats each
  /// month, so the last list saved up to it applies; Extra Cost is for
  /// its own month only.
  static Set<String> of(
    Map<String, Map<String, dynamic>> settingsByMonth,
    String monthKey,
    CostType cost,
  ) {
    if (cost == CostType.extra) {
      return read(settingsByMonth[monthKey]?[cost.excludedField]);
    }

    String? last;
    for (final entry in settingsByMonth.entries) {
      if (entry.key.compareTo(monthKey) <= 0 &&
          entry.value[cost.excludedField] is List &&
          (last == null || entry.key.compareTo(last) > 0)) {
        last = entry.key;
      }
    }
    return last == null
        ? <String>{}
        : read(settingsByMonth[last]![cost.excludedField]);
  }
}

/// What one member finally pays or receives for the month, once rent
/// and shared bills are added to their meal balance.
class MemberSettlement {
  const MemberSettlement({
    required this.id,
    required this.name,
    required this.mealBalance,
    required this.rent,
    required this.billShare,
    this.monthOnlyShare = 0,
    this.paid = 0,
    this.rentalOff = false,
    this.extraOff = false,
  });

  final String id;
  final String name;

  /// Meal balance from the monthly calculation. Positive when the
  /// member should receive money, negative when they owe.
  final double mealBalance;

  final double rent;
  final double billShare;

  /// Their equal share of the month's [MonthOnlyCost]s, and what they
  /// paid for them, which they get back.
  final double monthOnlyShare;
  final double paid;

  /// Their share of the Extra Cost less what they paid;
  /// negative when they paid more than their share.
  double get monthOnly => monthOnlyShare - paid;

  /// True when an admin left them out of Rental Cost or Extra Cost.
  final bool rentalOff;
  final bool extraOff;

  /// Rental Cost: rent and their share of the bills.
  double get rentalTotal => rent + billShare;

  /// Rental Cost and Extra Cost together: what they owe, or, when
  /// negative, what they get back.
  double get fixedTotal => rentalTotal + monthOnly;

  /// Positive when the member should receive, negative when they owe.
  double get exactTotal => mealBalance - fixedTotal;

  /// [exactTotal] rounded to a whole taka.
  int get finalTotal => exactTotal.round();
}

/// The rent and shared bills that apply to a month, and the month
/// they were saved in.
class FixedCosts {
  const FixedCosts({
    required this.monthKey,
    required this.rents,
    required this.bills,
  });

  /// The month these figures were entered for (`YYYY-MM`).
  final String monthKey;
  final Map<String, double> rents;
  final List<SharedBill> bills;

  bool get isEmpty => rents.isEmpty && bills.isEmpty;
}

/// Adds rent and equally shared bills to the monthly meal calculation.
///
/// Rent is entered per member. Shared bills are divided equally among
/// the current members; former members, and those an admin left out,
/// are not charged a share.
class FixedCostsCalculator {
  FixedCostsCalculator._();

  static double totalBills(List<SharedBill> bills) {
    return bills.fold<double>(0, (total, bill) => total + bill.amount);
  }

  /// How many share a cost: current members not in [off].
  static int sharers(List<MemberCalculation> members, Set<String> off) =>
      members
          .where((member) => !member.isFormer && !off.contains(member.id))
          .length;

  /// Each sharing member's equal share of the shared bills.
  static double billShare({
    required List<MemberCalculation> members,
    required List<SharedBill> bills,
    Set<String> off = const {},
  }) {
    final payers = sharers(members, off);
    if (payers == 0) return 0;

    return totalBills(bills) / payers;
  }

  static double totalMonthOnly(List<MonthOnlyCost> costs) {
    return costs.fold<double>(0, (total, cost) => total + cost.amount);
  }

  /// Each sharing member's equal share of [costs].
  static double monthOnlyShare({
    required List<MemberCalculation> members,
    required List<MonthOnlyCost> costs,
    Set<String> off = const {},
  }) {
    final payers = sharers(members, off);
    if (payers == 0) return 0;

    return totalMonthOnly(costs) / payers;
  }

  /// [rentalOff] and [extraOff] are the members an admin left out.
  static List<MemberSettlement> settle({
    required List<MemberCalculation> members,
    required Map<String, double> rents,
    required List<SharedBill> bills,
    List<MonthOnlyCost> monthOnly = const [],
    Set<String> rentalOff = const {},
    Set<String> extraOff = const {},
  }) {
    final share = billShare(members: members, bills: bills, off: rentalOff);
    final monthShare = monthOnlyShare(
      members: members,
      costs: monthOnly,
      off: extraOff,
    );

    // Paid back only when there is someone to share it.
    final paid = <String, double>{};
    final names = <String, String>{};
    if (sharers(members, extraOff) > 0) {
      for (final cost in monthOnly) {
        paid[cost.memberId] = (paid[cost.memberId] ?? 0) + cost.amount;
        names[cost.memberId] = cost.memberName;
      }
    }

    final ids = {for (final member in members) member.id};

    return [
      for (final member in members)
        MemberSettlement(
          id: member.id,
          name: member.name,
          mealBalance: member.exactBalance,
          rent: rentalOff.contains(member.id) ? 0 : rents[member.id] ?? 0,
          billShare: member.isFormer || rentalOff.contains(member.id)
              ? 0
              : share,
          monthOnlyShare: member.isFormer || extraOff.contains(member.id)
              ? 0
              : monthShare,
          paid: paid[member.id] ?? 0,
          rentalOff: rentalOff.contains(member.id),
          extraOff: extraOff.contains(member.id),
        ),
      // Someone who paid and has since left, with no meals or expenses
      // of their own this month, still gets the money back.
      for (final entry in paid.entries)
        if (!ids.contains(entry.key))
          MemberSettlement(
            id: entry.key,
            name: names[entry.key]!,
            mealBalance: 0,
            rent: 0,
            billShare: 0,
            paid: entry.value,
          ),
    ];
  }

  /// The fixed costs that apply to [monthKey]: the ones saved for that
  /// month, or else the most recent ones saved before it. Fixed costs
  /// therefore carry forward until an admin changes or resets them,
  /// and editing a later month never changes an earlier one.
  ///
  /// [settingsByMonth] maps `YYYY-MM` keys to saved monthly settings.
  /// Returns null when nothing has been saved up to that month.
  ///
  /// With [since], months before it are not looked at.
  static FixedCosts? resolve(
    Map<String, Map<String, dynamic>> settingsByMonth,
    String monthKey, {
    String? since,
  }) {
    final candidates =
        settingsByMonth.keys
            .where(
              (key) =>
                  key.compareTo(monthKey) <= 0 &&
                  (since == null || key.compareTo(since) >= 0),
            )
            .toList()
          ..sort((a, b) => b.compareTo(a));

    for (final key in candidates) {
      final data = settingsByMonth[key]!;

      // A month without these fields never had fixed costs saved.
      if (!data.containsKey('rents') && !data.containsKey('sharedBills')) {
        continue;
      }

      return FixedCosts(
        monthKey: key,
        rents: readRents(data['rents']),
        bills: readBills(data['sharedBills']),
      );
    }

    return null;
  }

  /// Reads the saved `rents` map, ignoring anything that is not a
  /// positive number.
  static Map<String, double> readRents(Object? data) {
    if (data is! Map) return const {};

    return {
      for (final entry in data.entries)
        if (entry.key is String &&
            entry.value is num &&
            (entry.value as num) > 0)
          entry.key as String: (entry.value as num).toDouble(),
    };
  }

  /// Reads the saved `sharedBills` list, ignoring malformed entries.
  static List<SharedBill> readBills(Object? data) {
    if (data is! List) return const [];

    return [
      for (final item in data)
        if (item is Map &&
            item['name'] is String &&
            item['amount'] is num &&
            (item['amount'] as num) > 0)
          SharedBill(
            name: (item['name'] as String).trim(),
            amount: (item['amount'] as num).toDouble(),
          ),
    ];
  }
}
