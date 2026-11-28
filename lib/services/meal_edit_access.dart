import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'activity_log.dart';
import 'hostel_settings.dart';
import 'meal_plan.dart';

/// Which days a member may enter or change their own meals on.
///
/// With Edit Their Entries on, any day of an open month, as always.
/// With it off, only today and later, unless an admin let that member
/// edit earlier days for one day. Admins can always edit any day. The
/// security rules check the same.
class MealEditAccess {
  const MealEditAccess({
    required this.isAdmin,
    required this.membersCanEdit,
    this.allowedUntil,
  });

  /// Everything allowed, used while the hostel is loading; the
  /// security rules still have the final say.
  static const MealEditAccess open = MealEditAccess(
    isAdmin: false,
    membersCanEdit: true,
  );

  /// The group field with each member's permission, as
  /// `{memberId: until}`. Written only when an admin gives one.
  static const String field = 'mealEditGrants';

  /// How long a permission given to one member lasts.
  static const Duration grantLength = Duration(days: 1);

  factory MealEditAccess.of(Map<String, dynamic>? groupData, String? userId) {
    final admins = groupData?['admins'] as List? ?? const [];
    return MealEditAccess(
      isAdmin: userId != null && admins.contains(userId),
      membersCanEdit: HostelSettings.fromGroupData(groupData).membersCanEdit,
      allowedUntil: grantOf(groupData, userId),
    );
  }

  final bool isAdmin;
  final bool membersCanEdit;

  /// Until when an admin let this member edit earlier days.
  final DateTime? allowedUntil;

  /// Until when [userId] may edit earlier days, when an admin let them.
  static DateTime? grantOf(Map<String, dynamic>? groupData, String? userId) {
    final grants = groupData?[field];
    if (userId == null || grants is! Map) return null;

    final until = grants[userId];
    return until is Timestamp ? until.toDate() : null;
  }

  bool hasGrantAt(DateTime now) {
    final until = allowedUntil;
    return until != null && now.isBefore(until);
  }

  /// True when earlier days may be entered or changed at [now].
  bool canEditPastAt(DateTime now) =>
      isAdmin || membersCanEdit || hasGrantAt(now);

  /// True when the meals of [day] may be entered or changed at [now].
  bool canEditDay(DateTime day, DateTime now) {
    if (canEditPastAt(now)) return true;
    return MealPlans.dateKey(day).compareTo(MealPlans.dateKey(now)) >= 0;
  }

  /// The first day that can be picked at [now], no earlier than
  /// [firstOpenDay].
  DateTime firstDay(DateTime firstOpenDay, DateTime now) {
    if (canEditPastAt(now)) return firstOpenDay;
    final today = DateTime(now.year, now.month, now.day);
    return today.isAfter(firstOpenDay) ? today : firstOpenDay;
  }
}

/// Reads and gives the one-day permissions.
class MealEditAccessService {
  MealEditAccessService._();

  static DocumentReference<Map<String, dynamic>> _group(String groupId) =>
      FirebaseFirestore.instance.collection('groups').doc(groupId);

  /// The signed-in member's access, kept up to date.
  static Stream<MealEditAccess> watch(String groupId) {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    return _group(groupId)
        .snapshots()
        .map((snapshot) => MealEditAccess.of(snapshot.data(), userId));
  }

  /// The signed-in member's access now. Allows everything when the
  /// hostel cannot be read; the security rules still have the final
  /// say.
  static Future<MealEditAccess> fetch(String groupId) async {
    try {
      final snapshot = await _group(groupId)
          .get()
          .timeout(const Duration(seconds: 4));
      return MealEditAccess.of(
        snapshot.data(),
        FirebaseAuth.instance.currentUser?.uid,
      );
    } catch (_) {
      return MealEditAccess.open;
    }
  }

  /// Lets [memberId] edit their earlier meals for one day, or stops
  /// it when [allow] is false. Admins only. Only this member's entry
  /// changes.
  static Future<void> setGrant({
    required String groupId,
    required String memberId,
    required String memberName,
    required bool allow,
  }) async {
    final until = DateTime.now().add(MealEditAccess.grantLength);
    final batch = FirebaseFirestore.instance.batch()
      ..update(_group(groupId), {
        FieldPath([MealEditAccess.field, memberId]): allow
            ? Timestamp.fromDate(until)
            : FieldValue.delete(),
      });
    ActivityLog.addTo(
      batch,
      groupId,
      kind: allow
          ? ActivityKind.mealEditsAllowed
          : ActivityKind.mealEditsStopped,
      memberId: memberId,
      memberName: memberName,
    );
    await batch.commit();
  }
}
