import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/group_member.dart';
import '../services/cost_share_service.dart';
import '../services/error_messages.dart';
import '../services/fixed_costs.dart';
import '../services/group_member_service.dart';
import '../services/hostel_settings.dart';
import '../services/month_archive.dart';
import '../services/monthly_calculator.dart';
import '../theme/app_theme.dart';

/// Which members share Rental Cost and Extra Cost. Everyone does until
/// an admin turns them off. Rental stays as set in later months; Extra
/// is for the one month. Opened from Balance Options; admins only.
class WhoSharesScreen extends StatefulWidget {
  const WhoSharesScreen({super.key, required this.groupId});

  final String groupId;

  @override
  State<WhoSharesScreen> createState() => _WhoSharesScreenState();
}

class _WhoSharesScreenState extends State<WhoSharesScreen> {
  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  late final Stream<HostelSettings> _settings = HostelSettingsService.watch(
    widget.groupId,
  );
  late final Stream<List<GroupMember>> _members = GroupMemberService.watch(
    widget.groupId,
  );
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _monthlySettings =
      FirebaseFirestore.instance
          .collection('groups')
          .doc(widget.groupId)
          .collection('monthlySettings')
          .snapshots();

  /// This month, and last month while it can still be changed.
  late final List<DateTime> _open = () {
    final now = DateTime.now();
    final previous = DateTime(now.year, now.month - 1);
    return [
      if (MonthLock.canEdit(previous, now)) previous,
      DateTime(now.year, now.month),
    ];
  }();

  late DateTime _month = _open.last;
  bool _isSaving = false;

  static String _name(DateTime month) =>
      '${_months[month.month - 1]} ${month.year}';

  Future<void> _set({
    required CostType cost,
    required GroupMember member,
    required bool shares,
    required Set<String> excluded,
    required List<GroupMember> members,
  }) async {
    final messenger = ScaffoldMessenger.of(context);

    // A cost needs someone to share it.
    if (!shares &&
        members.every(
          (other) => other.id == member.id || excluded.contains(other.id),
        )) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('At least one member must share ${cost.title}.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      if (!await ensureHostelEditable(context, widget.groupId)) return;

      await CostShareService.setShares(
        groupId: widget.groupId,
        monthKey: MonthlyCalculator.monthKey(_month),
        monthName: _name(_month),
        cost: cost,
        memberId: member.id,
        memberName: member.name,
        shares: shares,
        carried: excluded,
      );
    } on FirebaseException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            saveErrorMessage(error, fallback: 'Unable to save the change.'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Who Shares')),
      body: StreamBuilder<HostelSettings>(
        stream: _settings,
        builder: (context, settings) =>
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _monthlySettings,
              builder: (context, monthly) => StreamBuilder<List<GroupMember>>(
                stream: _members,
                builder: (context, members) {
                  if (settings.hasError ||
                      monthly.hasError ||
                      members.hasError) {
                    return const Center(child: Text('Unable to load.'));
                  }
                  if (!settings.hasData ||
                      !monthly.hasData ||
                      !members.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  return _content(settings.data!.balanceOptions, {
                    for (final document in monthly.data!.docs)
                      document.id: document.data(),
                  }, members.data!);
                },
              ),
            ),
      ),
    );
  }

  Widget _content(
    BalanceOptions options,
    Map<String, Map<String, dynamic>> settingsByMonth,
    List<GroupMember> members,
  ) {
    final monthKey = MonthlyCalculator.monthKey(_month);
    final excluded = {
      if (options.usesFixedCosts(monthKey))
        CostType.rental: CostExclusions.of(
          settingsByMonth,
          monthKey,
          CostType.rental,
        ),
      if (options.usesExtraCost(monthKey))
        CostType.extra: CostExclusions.of(
          settingsByMonth,
          monthKey,
          CostType.extra,
        ),
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        if (_open.length > 1)
          Center(
            child: SegmentedButton<DateTime>(
              segments: [
                for (final month in _open)
                  ButtonSegment(value: month, label: Text(_name(month))),
              ],
              selected: {_month},
              onSelectionChanged: (chosen) =>
                  setState(() => _month = chosen.first),
            ),
          )
        else
          Text(_name(_month), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        if (excluded.isEmpty)
          const Text('Rental Cost and Extra Cost are off for this month.')
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Container(
                  color: AppTheme.surfaceSoft,
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                  child: Row(
                    children: [
                      const Expanded(child: _Heading('Member')),
                      for (final cost in excluded.keys)
                        SizedBox(
                          width: 72,
                          child: Center(child: _Heading(cost.shortTitle)),
                        ),
                    ],
                  ),
                ),
                for (final (index, member) in members.indexed) ...[
                  if (index > 0) const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            member.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppTheme.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        for (final entry in excluded.entries)
                          SizedBox(
                            width: 72,
                            child: Center(
                              child: Transform.scale(
                                scale: 0.78,
                                child: Switch(
                                  value: !entry.value.contains(member.id),
                                  onChanged: _isSaving
                                      ? null
                                      : (shares) => _set(
                                          cost: entry.key,
                                          member: member,
                                          shares: shares,
                                          excluded: entry.value,
                                          members: members,
                                        ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppTheme.textSecondary,
        fontSize: 12.5,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}
