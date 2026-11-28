import 'package:cloud_firestore/cloud_firestore.dart';

import 'activity_log.dart';
import 'fixed_costs.dart';
import 'meal_plan.dart';

/// Adds, changes and deletes [MonthOnlyCost]s, each with a record in
/// Accountability. Only that one entry of the month's settings is
/// written; nothing else changes. Admins only.
class MonthOnlyCostService {
  MonthOnlyCostService._();

  static const String _section = 'Only for This Month';

  static DocumentReference<Map<String, dynamic>> _settings(
    String groupId,
    String monthKey,
  ) => FirebaseFirestore.instance
      .collection('groups')
      .doc(groupId)
      .collection('monthlySettings')
      .doc(monthKey);

  static String _amount(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(2);

  /// "৳100 · Paid by Rahim · Only for This Month".
  static String _details(MonthOnlyCost cost) =>
      '৳${_amount(cost.amount)} · Paid by ${cost.memberName} · $_section';

  /// Saves [cost] in [monthKey]: a new one when [previous] is null,
  /// otherwise in place of [previous].
  static Future<void> save({
    required String groupId,
    required String monthKey,
    required String memberId,
    required String memberName,
    required String item,
    required double amount,
    MonthOnlyCost? previous,
  }) async {
    final reference = _settings(groupId, monthKey);
    final cost = MonthOnlyCost(
      id: previous?.id ?? reference.collection('_').doc().id,
      memberId: memberId,
      memberName: memberName,
      item: item.trim(),
      amount: amount,
      dateKey: previous?.dateKey ?? MealPlans.dateKey(DateTime.now()),
    );

    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final settings = await transaction.get(reference);

      if (settings.exists) {
        transaction.update(reference, {
          FieldPath([MonthOnlyCost.field, cost.id]): cost.toData(),
        });
      } else {
        // The rules need a month's figures on every settings document.
        transaction.set(reference, {
          'monthKey': monthKey,
          'minimumMeals': 0,
          'shopDue': 0,
          MonthOnlyCost.field: {cost.id: cost.toData()},
        });
      }

      ActivityLog.addToTransaction(
        transaction,
        groupId,
        kind: previous == null
            ? ActivityKind.expenseAdded
            : ActivityKind.expenseChanged,
        subject: cost.item,
        day: cost.dateKey,
        details: previous == null
            ? _details(cost)
            : '${previous.item} ${_details(previous)} → '
                  '${cost.item} ${_details(cost)}',
      );
    });
  }

  static Future<void> delete({
    required String groupId,
    required String monthKey,
    required MonthOnlyCost cost,
  }) async {
    final batch = FirebaseFirestore.instance.batch()
      ..update(_settings(groupId, monthKey), {
        FieldPath([MonthOnlyCost.field, cost.id]): FieldValue.delete(),
      });
    ActivityLog.addTo(
      batch,
      groupId,
      kind: ActivityKind.expenseDeleted,
      subject: cost.item,
      day: cost.dateKey,
      details: _details(cost),
    );
    await batch.commit();
  }
}
