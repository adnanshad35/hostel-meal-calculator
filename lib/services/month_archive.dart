import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'group_member_service.dart';
import 'meal_plan.dart';
import 'meal_plan_service.dart';
import 'month_records.dart';
import 'month_rules.dart';
import 'hostel_settings.dart';
import 'monthly_calculator.dart';

/// When a month's meals and expenses may still be changed.
///
/// A month is open while it runs and for the first [lastEditDay] days
/// of the next one; after that it is locked. Its entries are shown for
/// one more month, then only its summary is. No entry is ever deleted
/// for being old.
class MonthLock {
  MonthLock._();

  /// The last day of the next month on which a month can be changed.
  static const lastEditDay = 7;

  /// True while the meals and expenses of [month] may be changed.
  static bool canEdit(DateTime month, DateTime now) {
    final current = DateTime(now.year, now.month);
    final target = DateTime(month.year, month.month);
    final previous = DateTime(now.year, now.month - 1);

    return target == current || (target == previous && now.day <= lastEditDay);
  }

  /// The earliest date a meal or expense can be entered for at [now].
  static DateTime firstEditableDay(DateTime now) {
    return now.day <= lastEditDay
        ? DateTime(now.year, now.month - 1)
        : DateTime(now.year, now.month);
  }

  /// True once [month]'s meals and expenses can no longer change, so
  /// its summary is the last word.
  static bool isFinal(DateTime month, DateTime now) {
    final target = DateTime(month.year, month.month);
    return target.isBefore(DateTime(now.year, now.month)) &&
        !canEdit(month, now);
  }

  /// True when [month]'s own records are no longer shown at [now]:
  /// only its summary is. Last month is shown in full.
  static bool isSummaryOnly(DateTime month, DateTime now) {
    return DateTime(
      month.year,
      month.month,
    ).isBefore(DateTime(now.year, now.month - 1));
  }
}

/// A month's calculation as saved in its `monthlySettings` document,
/// under `summary`, so it outlives the month's own records.
class MonthSummary {
  MonthSummary._();

  static Map<String, dynamic> toMap(
    MonthlyCalculation result, {
    required bool isFinal,
  }) {
    return {
      'isFinal': isFinal,
      'mealRate': result.mealRate,
      'totalMealNumber': result.totalMealNumber,
      'totalActualMeals': result.totalActualMeals,
      'memberPaidExpenses': result.memberPaidExpenses,
      'shopDue': result.shopDue,
      'totalExpense': result.totalExpense,
      'members': [
        for (final member in result.members)
          {
            'id': member.id,
            'name': member.name,
            'isFormer': member.isFormer,
            'actualMeals': member.actualMeals,
            'mealNumber': member.mealNumber,
            'spending': member.spending,
            'mealExpense': member.mealExpense,
            'exactBalance': member.exactBalance,
            'finalBalance': member.finalBalance,
          },
      ],
      'savedAt': FieldValue.serverTimestamp(),
    };
  }

  /// The calculation saved in [settings], or null when there is none.
  static MonthlyCalculation? fromSettings(Map<String, dynamic>? settings) {
    final summary = settings?['summary'];
    if (summary is! Map) return null;

    double number(Map data, String key) => (data[key] as num?)?.toDouble() ?? 0;

    return MonthlyCalculation(
      totalMealNumber: number(summary, 'totalMealNumber'),
      totalActualMeals: number(summary, 'totalActualMeals'),
      memberPaidExpenses: number(summary, 'memberPaidExpenses'),
      shopDue: number(summary, 'shopDue'),
      totalExpense: number(summary, 'totalExpense'),
      mealRate: number(summary, 'mealRate'),
      members: [
        for (final member in (summary['members'] as List?) ?? const [])
          if (member is Map)
            MemberCalculation(
              id: member['id'] as String? ?? '',
              name: member['name'] as String? ?? 'Member',
              isFormer: member['isFormer'] == true,
              actualMeals: number(member, 'actualMeals'),
              mealNumber: number(member, 'mealNumber'),
              spending: number(member, 'spending'),
              mealExpense: number(member, 'mealExpense'),
              exactBalance: number(member, 'exactBalance'),
              finalBalance: (member['finalBalance'] as num?)?.round() ?? 0,
            ),
      ],
    );
  }

  /// True when [settings] holds a summary that can no longer change.
  static bool isFinal(Map<String, dynamic>? settings) {
    final summary = settings?['summary'];
    return summary is Map && summary['isFinal'] == true;
  }
}

/// Saves each past month's summary. Run by an admin's app, since there
/// is no server. It goes by the server's date, never the phone's, so a
/// wrong phone date cannot close a month early. It deletes nothing.
class MonthArchive {
  MonthArchive._();

  /// How many past months are looked at.
  static const monthsBack = 12;

  /// Hostels already handled since the app started.
  static final Set<String> _done = {};

  /// Runs at most once per hostel each time the app starts. Failures
  /// are left for the next start.
  static Future<void> runOnce(String groupId) async {
    if (!_done.add(groupId)) return;

    try {
      await _run(groupId, await _serverNow());
    } catch (error) {
      _done.remove(groupId);
      debugPrint('Month archive failed: $error');
    }
  }

  /// The time now by the server, written to the admin's own profile and
  /// read back. Throws when offline, and the summaries wait.
  static Future<DateTime> _serverNow() async {
    const limit = Duration(seconds: 10);
    final profile = FirebaseFirestore.instance
        .collection('users')
        .doc(FirebaseAuth.instance.currentUser!.uid);

    await profile
        .set({
          'clockCheckedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true))
        .timeout(limit);
    final saved = await profile
        .get(const GetOptions(source: Source.server))
        .timeout(limit);

    return (saved.data()!['clockCheckedAt'] as Timestamp).toDate();
  }

  static Future<void> _run(String groupId, DateTime now) async {
    final group = FirebaseFirestore.instance.collection('groups').doc(groupId);
    final groupData = (await group.get()).data();
    final created = (groupData?['createdAt'] as Timestamp?)?.toDate();
    final balance = HostelSettings.fromGroupData(groupData).balanceOptions;
    final settingsSnapshot = await group.collection('monthlySettings').get();
    final settingsByMonth = {
      for (final document in settingsSnapshot.docs)
        document.id: document.data(),
    };

    List<CalcMember>? members;
    List<MemberMealPlan>? plans;

    for (var back = 1; back <= monthsBack; back++) {
      final month = DateTime(now.year, now.month - back);
      if (created != null &&
          month.isBefore(DateTime(created.year, created.month))) {
        break;
      }

      final key = MonthlyCalculator.monthKey(month);
      final settings = settingsByMonth[key];
      final isFinal = MonthLock.isFinal(month, now);
      final hasFinalSummary = MonthSummary.isFinal(settings);
      final reference = group.collection('monthlySettings').doc(key);
      final kept = {
        'monthKey': key,
        'minimumMeals': (settings?['minimumMeals'] as num?)?.toDouble() ?? 0,
        'shopDue': (settings?['shopDue'] as num?)?.toDouble() ?? 0,
      };

      // Once a summary is final, nothing changes.
      if (!hasFinalSummary) {
        members ??= [
          for (final member in await GroupMemberService.fetchActive(groupId))
            CalcMember(id: member.id, name: member.name),
        ];
        plans ??= await MealPlanService.fetchAll(groupId);

        final result = await _calculate(
          groupId: groupId,
          month: month,
          members: members,
          plans: plans,
          // The saved figures are kept as they are; one switched off
          // counts as zero.
          minimumMeals: balance.minimumMealsOf(settings, key),
          shopDue: balance.shopDueOf(settings, key),
          rules: MonthRules.fromSettings(settings),
          now: now,
        );

        await reference.set({
          ...kept,
          'summary': MonthSummary.toMap(result, isFinal: isFinal),
        }, SetOptions(merge: true));
      }
    }
  }

  static Future<MonthlyCalculation> _calculate({
    required String groupId,
    required DateTime month,
    required List<CalcMember> members,
    required List<MemberMealPlan> plans,
    required double minimumMeals,
    required double shopDue,
    required MonthRules rules,
    required DateTime now,
  }) async {
    final mealsSnapshot = await MonthRecords.meals(groupId, month).get();
    final expensesSnapshot = await MonthRecords.expenses(groupId, month).get();
    final meals = [
      for (final document in mealsSnapshot.docs)
        MealRecord.fromData(document.id, document.data()),
    ];

    return MonthlyCalculator.calculate(
      month: month,
      members: members,
      meals: [
        ...meals,
        ...MealPlans.automaticMeals(
          plans: plans,
          meals: meals,
          activeMemberIds: {for (final member in members) member.id},
          month: month,
          today: now,
        ),
      ],
      expenses: [
        for (final document in expensesSnapshot.docs)
          ExpenseRecord(
            paidById: document.data()['paidById'] as String?,
            paidByName: document.data()['paidByName'] as String?,
            date: (document.data()['date'] as Timestamp?)?.toDate(),
            amount: (document.data()['amount'] as num?)?.toDouble() ?? 0,
          ),
      ],
      minimumMeals: minimumMeals,
      shopDue: shopDue,
      rules: rules,
    );
  }
}
