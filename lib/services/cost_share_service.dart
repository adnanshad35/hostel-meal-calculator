import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'activity_log.dart';
import 'fixed_costs.dart';

/// Turns a member's share of Rental Cost or Extra Cost off or on for a
/// month, with a record in Accountability. Only that list in the
/// month's settings is written; nothing else changes. Admins only.
class CostShareService {
  CostShareService._();

  /// [carried] is who was left out of [monthKey] before this change,
  /// for a month that has no list of its own yet.
  static Future<void> setShares({
    required String groupId,
    required String monthKey,
    required String monthName,
    required CostType cost,
    required String memberId,
    required String memberName,
    required bool shares,
    required Set<String> carried,
  }) async {
    final reference = FirebaseFirestore.instance
        .collection('groups')
        .doc(groupId)
        .collection('monthlySettings')
        .doc(monthKey);
    final uid = FirebaseAuth.instance.currentUser!.uid;

    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final settings = await transaction.get(reference);
      final saved = settings.data()?[cost.excludedField];
      final excluded = saved is List
          ? CostExclusions.read(saved)
          : {...carried};

      if (shares ? !excluded.remove(memberId) : !excluded.add(memberId)) {
        return;
      }

      final change = <String, Object>{
        cost.excludedField: excluded.toList()..sort(),
        'updatedBy': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (settings.exists) {
        transaction.update(reference, change);
      } else {
        // The rules need a month's figures on every settings document.
        transaction.set(reference, {
          'monthKey': monthKey,
          'minimumMeals': 0,
          'shopDue': 0,
          ...change,
        });
      }

      ActivityLog.addToTransaction(
        transaction,
        groupId,
        kind: shares ? ActivityKind.settingOn : ActivityKind.settingOff,
        subject: '${cost.title} for $memberName',
        day: monthKey,
        details: monthName,
      );
    });
  }
}
