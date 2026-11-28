import 'package:cloud_firestore/cloud_firestore.dart';

import 'activity_log.dart';
import 'fixed_costs.dart';
import 'meal_plan.dart';
import 'monthly_calculator.dart';

/// Saves and deletes [FixedContribution]s, in the month's settings
/// under [FixedContribution.field]. Only that one entry is written;
/// nothing else in the month changes. Admins only.
class FixedContributionService {
  FixedContributionService._();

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

  /// "Broom (Fixed Cost)".
  static String _subject(String item) =>
      '${item.isEmpty ? 'Fixed Cost' : item} (Fixed Cost)';

  static Future<void> add({
    required String groupId,
    required DateTime date,
    required String item,
    required List<FixedPart> parts,
  }) async {
    final monthKey = MonthlyCalculator.monthKey(date);
    final reference = _settings(groupId, monthKey);
    final contribution = FixedContribution(
      id: reference.collection('_').doc().id,
      item: item.trim(),
      dateKey: MealPlans.dateKey(date),
      parts: [
        for (final part in parts)
          if (part.amount > 0) part,
      ],
    );

    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final settings = await transaction.get(reference);

      if (settings.exists) {
        transaction.update(reference, {
          FieldPath([FixedContribution.field, contribution.id]): contribution
              .toData(),
        });
      } else {
        // The rules need a month's figures on every settings document.
        transaction.set(reference, {
          'monthKey': monthKey,
          'minimumMeals': 0,
          'shopDue': 0,
          FixedContribution.field: {contribution.id: contribution.toData()},
        });
      }

      ActivityLog.addToTransaction(
        transaction,
        groupId,
        kind: ActivityKind.expenseAdded,
        subject: _subject(contribution.item),
        day: contribution.dateKey,
        details:
            '৳${_amount(contribution.total)} · '
            '${contribution.parts.length <= 3 ? contribution.parts.map((part) => part.memberName).join(', ') : '${contribution.parts.length} members'}',
      );
    });
  }

  static Future<void> delete({
    required String groupId,
    required String monthKey,
    required FixedContribution contribution,
  }) async {
    final batch = FirebaseFirestore.instance.batch()
      ..update(_settings(groupId, monthKey), {
        FieldPath([FixedContribution.field, contribution.id]):
            FieldValue.delete(),
      });
    ActivityLog.addTo(
      batch,
      groupId,
      kind: ActivityKind.expenseDeleted,
      subject: _subject(contribution.item),
      day: contribution.dateKey,
      details: '৳${_amount(contribution.total)}',
    );
    await batch.commit();
  }
}
