import 'monthly_calculator.dart';

/// A monthly bill shared equally by the members, such as Wi-Fi,
/// electricity, or the chef's salary.
class SharedBill {
  const SharedBill({required this.name, required this.amount});

  final String name;
  final double amount;

  Map<String, dynamic> toData() => {'name': name, 'amount': amount};
}

/// One member's part of a [FixedContribution].
class FixedPart {
  const FixedPart({
    required this.memberId,
    required this.memberName,
    required this.amount,
  });

  final String memberId;
  final String memberName;
  final double amount;

  Map<String, dynamic> toData() => {
    'memberId': memberId,
    'memberName': memberName,
    'amount': amount,
  };
}

/// Something bought for the hostel as a fixed cost, such as a broom,
/// with who paid for it. Added from Initial Share as a Fixed Cost.
///
/// Unlike rent and bills it belongs to its own month only. Its total
/// is shared equally by the current members, like a bill, and each
/// contributor gets back what they paid. It is never an expense, so it
/// does not change the meal rate.
class FixedContribution {
  const FixedContribution({
    required this.id,
    required this.item,
    required this.dateKey,
    required this.parts,
  });

  /// The month settings field, as `{id: {item, dateKey, parts}}`.
  static const String field = 'fixedContributions';

  final String id;

  /// What it was for, such as "Broom".
  final String item;

  /// The day it was bought, as `YYYY-MM-DD`.
  final String dateKey;
  final List<FixedPart> parts;

  double get total => parts.fold(0, (sum, part) => sum + part.amount);

  Map<String, dynamic> toData() => {
    'item': item,
    'dateKey': dateKey,
    'parts': [for (final part in parts) part.toData()],
  };

  /// The contributions saved in a month's settings, newest first,
  /// ignoring malformed ones.
  static List<FixedContribution> fromSettings(Map<String, dynamic>? settings) {
    final saved = settings?[field];
    if (saved is! Map) return const [];

    final contributions = <FixedContribution>[];
    saved.forEach((id, value) {
      if (id is! String || value is! Map) return;

      final parts = [
        for (final part in value['parts'] is List ? value['parts'] : const [])
          if (part is Map &&
              part['memberId'] is String &&
              part['amount'] is num &&
              (part['amount'] as num) > 0)
            FixedPart(
              memberId: part['memberId'] as String,
              memberName: part['memberName'] as String? ?? 'Member',
              amount: (part['amount'] as num).toDouble(),
            ),
      ];
      if (parts.isEmpty) return;

      contributions.add(
        FixedContribution(
          id: id,
          item: (value['item'] as String? ?? '').trim(),
          dateKey: value['dateKey'] as String? ?? '',
          parts: parts,
        ),
      );
    });

    contributions.sort((a, b) => b.dateKey.compareTo(a.dateKey));
    return contributions;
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
    this.extraShare = 0,
    this.extraPaid = 0,
  });

  final String id;
  final String name;

  /// Meal balance from the monthly calculation. Positive when the
  /// member should receive money, negative when they owe.
  final double mealBalance;

  final double rent;
  final double billShare;

  /// Their equal share of the month's [FixedContribution]s, and what
  /// they paid towards them.
  final double extraShare;
  final double extraPaid;

  /// Their share of the extra costs, less what they paid for them;
  /// negative when they paid more than their share.
  double get extra => extraShare - extraPaid;

  /// Rent, bills and extra costs together: what they owe for fixed
  /// costs, or, when negative, what they get back.
  double get fixedTotal => rent + billShare + extra;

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
/// the current members; former members are not charged a share.
class FixedCostsCalculator {
  FixedCostsCalculator._();

  static double totalBills(List<SharedBill> bills) {
    return bills.fold<double>(0, (total, bill) => total + bill.amount);
  }

  /// Each current member's equal share of the shared bills.
  static double billShare({
    required List<MemberCalculation> members,
    required List<SharedBill> bills,
  }) {
    final payers = members.where((member) => !member.isFormer).length;
    if (payers == 0) return 0;

    return totalBills(bills) / payers;
  }

  /// The total of [contributions].
  static double totalExtra(List<FixedContribution> contributions) {
    return contributions.fold<double>(0, (total, item) => total + item.total);
  }

  /// Each current member's equal share of [contributions].
  static double extraShare({
    required List<MemberCalculation> members,
    required List<FixedContribution> contributions,
  }) {
    final payers = members.where((member) => !member.isFormer).length;
    if (payers == 0) return 0;

    return totalExtra(contributions) / payers;
  }

  static List<MemberSettlement> settle({
    required List<MemberCalculation> members,
    required Map<String, double> rents,
    required List<SharedBill> bills,
    List<FixedContribution> contributions = const [],
  }) {
    final share = billShare(members: members, bills: bills);
    final extra = extraShare(members: members, contributions: contributions);
    final paid = <String, double>{};
    for (final contribution in contributions) {
      for (final part in contribution.parts) {
        paid[part.memberId] = (paid[part.memberId] ?? 0) + part.amount;
      }
    }

    return [
      for (final member in members)
        MemberSettlement(
          id: member.id,
          name: member.name,
          mealBalance: member.exactBalance,
          rent: rents[member.id] ?? 0,
          billShare: member.isFormer ? 0 : share,
          extraShare: member.isFormer ? 0 : extra,
          extraPaid: paid[member.id] ?? 0,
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
