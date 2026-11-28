import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/group_member.dart';
import '../services/error_messages.dart';
import '../services/fixed_contribution_service.dart';
import '../services/fixed_costs.dart';
import '../services/group_member_service.dart';
import '../services/initial_share.dart';
import '../services/meal_plan.dart';
import '../services/month_records.dart';
import '../services/monthly_calculator.dart';
import '../theme/app_theme.dart';

String _amountText(double value) =>
    value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(2);

String _dateText(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

/// The month's Initial Shares, each with every member's contribution.
/// Admins add and delete them while the month is open.
class InitialShareScreen extends StatefulWidget {
  const InitialShareScreen({
    super.key,
    required this.groupId,
    required this.month,
    required this.monthName,
    required this.canAdd,
    required this.canDelete,
    this.fixedCostsOn = false,
  });

  final String groupId;
  final DateTime month;
  final String monthName;

  /// Admins, while the month is open and Initial Share is on.
  final bool canAdd;

  /// Admins, while the month is open, even with Initial Share off.
  final bool canDelete;

  /// True while the Fixed Costs option is on for the month, so a share
  /// can also be added as a Fixed Cost.
  final bool fixedCostsOn;

  @override
  State<InitialShareScreen> createState() => _InitialShareScreenState();
}

class _InitialShareScreenState extends State<InitialShareScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _expenses =
      MonthRecords.expenses(widget.groupId, widget.month).snapshots();

  /// The month's settings, for the shares added as a Fixed Cost.
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _settings =
      FirebaseFirestore.instance
          .collection('groups')
          .doc(widget.groupId)
          .collection('monthlySettings')
          .doc(MonthlyCalculator.monthKey(widget.month))
          .snapshots();

  bool _isDeleting = false;

  void _add() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _InitialShareForm(
          groupId: widget.groupId,
          month: widget.month,
          fixedCostsOn: widget.fixedCostsOn,
        ),
      ),
    );
  }

  Future<void> _delete(InitialShare share) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Initial Share?'),
        content: Text(
          '৳${_amountText(share.total)} from '
          '${share.contributions.length} members, '
          '${_dateText(share.date)}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    if (!await ensureHostelEditable(context, widget.groupId)) return;
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isDeleting = true);
    try {
      await InitialShareService.delete(groupId: widget.groupId, share: share);
    } on FirebaseException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            saveErrorMessage(error, fallback: 'Unable to delete the share.'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  Future<void> _deleteFixed(FixedContribution contribution) async {
    final name = contribution.item.isEmpty ? 'Fixed Cost' : contribution.item;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete $name?'),
        content: Text(
          '৳${_amountText(contribution.total)} Fixed Cost, '
          '${_dateText(DateTime.parse(contribution.dateKey))}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    if (!await ensureHostelEditable(context, widget.groupId)) return;
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isDeleting = true);
    try {
      await FixedContributionService.delete(
        groupId: widget.groupId,
        monthKey: MonthlyCalculator.monthKey(widget.month),
        contribution: contribution,
      );
    } on FirebaseException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            saveErrorMessage(error, fallback: 'Unable to delete it.'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Initial Share')),
      floatingActionButton: widget.canAdd
          ? FloatingActionButton.extended(
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: const Text('Add Initial Share'),
            )
          : null,
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _expenses,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Unable to load the shares.'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final shares = InitialShare.fromExpenses(snapshot.data!.docs);

          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: _settings,
            builder: (context, settings) {
              final fixed = FixedContribution.fromSettings(
                settings.data?.data(),
              );
              return _list(shares, fixed);
            },
          );
        },
      ),
    );
  }

  Widget _list(List<InitialShare> shares, List<FixedContribution> fixed) {
    final total =
        shares.fold<double>(0, (running, share) => running + share.total) +
        FixedCostsCalculator.totalExtra(fixed);

    // Newest first, Meal Cost and Fixed Cost together.
    final cards = <(String, Widget)>[
      for (final share in shares)
        (
          MealPlans.dateKey(share.date),
          _ShareCard(
            title: _dateText(share.date),
            tag: 'Meal Cost',
            total: share.total,
            parts: [
              for (final contribution in share.contributions)
                (contribution.memberName, contribution.amount),
            ],
            onDelete: widget.canDelete && !_isDeleting
                ? () => _delete(share)
                : null,
          ),
        ),
      for (final contribution in fixed)
        (
          contribution.dateKey,
          _ShareCard(
            title:
                '${contribution.item.isEmpty ? 'Fixed Cost' : contribution.item}'
                ' · ${_dateText(DateTime.parse(contribution.dateKey))}',
            tag: 'Fixed Cost',
            total: contribution.total,
            parts: [
              for (final part in contribution.parts)
                (part.memberName, part.amount),
            ],
            onDelete: widget.canDelete && !_isDeleting
                ? () => _deleteFixed(contribution)
                : null,
          ),
        ),
    ]..sort((a, b) => b.$1.compareTo(a.$1));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(
              Icons.savings_outlined,
              color: AppTheme.primary,
            ),
            title: Text(
              widget.monthName,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            trailing: Text(
              '৳${_amountText(total)}',
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        if (cards.isEmpty)
          const Padding(
            padding: EdgeInsets.all(28),
            child: Text(
              'No Initial Share This Month',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
        for (final card in cards) card.$2,
      ],
    );
  }
}

/// One share: its title, whether it is a Meal Cost or a Fixed Cost,
/// and each contributor's part.
class _ShareCard extends StatelessWidget {
  const _ShareCard({
    required this.title,
    required this.tag,
    required this.total,
    required this.parts,
    required this.onDelete,
  });

  final String title;
  final String tag;
  final double total;

  /// Each contributor's name and amount.
  final List<(String, double)> parts;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final isFixed = tag == 'Fixed Cost';
    final color = isFixed ? AppTheme.accentDeep : AppTheme.primary;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          tag,
                          style: TextStyle(
                            color: color,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '৳${_amountText(total)}',
                  style: TextStyle(
                    color: color,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (onDelete != null)
                  IconButton(
                    tooltip: 'Delete',
                    onPressed: onDelete,
                    icon: const Icon(
                      Icons.delete_outline,
                      color: AppTheme.danger,
                    ),
                  )
                else
                  const SizedBox(width: 10, height: 48),
              ],
            ),
            const Divider(height: 8),
            for (final (name, amount) in parts)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 6, 10, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      '৳${_amountText(amount)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Adds an Initial Share: the total, and each contributor's part. Every
/// member starts ticked with an equal part, so an admin only changes
/// the exceptions.
class _InitialShareForm extends StatefulWidget {
  const _InitialShareForm({
    required this.groupId,
    required this.month,
    required this.fixedCostsOn,
  });

  final String groupId;
  final DateTime month;

  /// True when Fixed Cost can be chosen as the Cost Type.
  final bool fixedCostsOn;

  @override
  State<_InitialShareForm> createState() => _InitialShareFormState();
}

class _Contributor {
  _Contributor(this.member);

  final GroupMember member;
  bool isIncluded = true;
  final TextEditingController amount = TextEditingController();

  double get value => double.tryParse(amount.text.trim()) ?? 0;
}

class _InitialShareFormState extends State<_InitialShareForm> {
  final _total = TextEditingController();
  final _item = TextEditingController();

  /// Meal Cost (an expense, in the meal rate) or Fixed Cost (shared
  /// with rent and bills, never in the meal rate).
  bool _isFixed = false;
  List<_Contributor>? _contributors;
  late DateTime _date = _defaultDate();
  bool _isSaving = false;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  @override
  void dispose() {
    _total.dispose();
    _item.dispose();
    for (final contributor in _contributors ?? const <_Contributor>[]) {
      contributor.amount.dispose();
    }
    super.dispose();
  }

  /// Today in the current month, or the last day of an earlier one.
  DateTime _defaultDate() {
    final now = DateTime.now();
    final lastDay = DateTime(widget.month.year, widget.month.month + 1, 0);
    final today = DateTime(now.year, now.month, now.day);
    return today.isBefore(lastDay) ? today : lastDay;
  }

  Future<void> _loadMembers() async {
    try {
      final members = await GroupMemberService.fetchActive(widget.groupId);
      if (!mounted) return;
      setState(() {
        _contributors = [for (final member in members) _Contributor(member)];
      });
    } catch (error) {
      if (mounted) setState(() => _loadError = error);
    }
  }

  double get _totalValue => double.tryParse(_total.text.trim()) ?? 0;

  List<_Contributor> get _included => [
    for (final contributor in _contributors ?? const <_Contributor>[])
      if (contributor.isIncluded) contributor,
  ];

  double get _contributed =>
      _included.fold(0, (running, contributor) => running + contributor.value);

  /// Divides the total equally among the ticked members.
  void _splitEqually() {
    final included = _included;
    final parts = InitialShare.splitEqually(_totalValue, included.length);

    for (var index = 0; index < included.length; index++) {
      included[index].amount.text = parts[index] > 0
          ? _amountText(parts[index])
          : '';
    }
    for (final contributor in _contributors ?? const <_Contributor>[]) {
      if (!contributor.isIncluded) contributor.amount.text = '';
    }
    setState(() {});
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final first = DateTime(widget.month.year, widget.month.month);
    final monthEnd = DateTime(widget.month.year, widget.month.month + 1, 0);
    final today = DateTime(now.year, now.month, now.day);
    final last = monthEnd.isBefore(today) ? monthEnd : today;

    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String message) =>
        messenger.showSnackBar(SnackBar(content: Text(message)));

    final total = _totalValue;
    final included = _included.where((c) => c.value > 0).toList();

    if (_isFixed && _item.text.trim().isEmpty) {
      return say('Enter what it was for.');
    }
    if (total <= 0) return say('Enter the total amount.');
    if (included.isEmpty) return say('Choose at least one contributor.');
    if ((_contributed - total).abs() > 0.009) {
      return say(
        'The contributions add up to ৳${_amountText(_contributed)}, '
        'not ৳${_amountText(total)}.',
      );
    }

    if (!await ensureHostelEditable(context, widget.groupId)) return;
    if (!mounted) return;

    setState(() => _isSaving = true);
    try {
      if (_isFixed) {
        await FixedContributionService.add(
          groupId: widget.groupId,
          date: _date,
          item: _item.text,
          parts: [
            for (final contributor in included)
              FixedPart(
                memberId: contributor.member.id,
                memberName: contributor.member.name,
                amount: contributor.value,
              ),
          ],
        );
      } else {
        await InitialShareService.add(
          groupId: widget.groupId,
          date: _date,
          contributions: [
            for (final contributor in included)
              ShareContribution(
                memberId: contributor.member.id,
                memberName: contributor.member.name,
                amount: contributor.value,
              ),
          ],
        );
      }
      if (mounted) Navigator.of(context).pop();
    } on FirebaseException catch (error) {
      say(saveErrorMessage(error, fallback: 'Unable to save the share.'));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contributors = _contributors;
    final difference = _contributed - _totalValue;
    final adds = difference.abs() <= 0.009;

    return Scaffold(
      appBar: AppBar(title: const Text('Add Initial Share')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: _isSaving || contributors == null ? null : _save,
            child: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
        ),
      ),
      body: _loadError != null
          ? const Center(child: Text('Unable to load the members.'))
          : contributors == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                if (widget.fixedCostsOn) ...[
                  const Text(
                    'Cost Type',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: false,
                        icon: Icon(Icons.restaurant_outlined),
                        label: Text('Meal Cost'),
                      ),
                      ButtonSegment(
                        value: true,
                        icon: Icon(Icons.home_work_outlined),
                        label: Text('Fixed Cost'),
                      ),
                    ],
                    selected: {_isFixed},
                    onSelectionChanged: (selected) {
                      _isFixed = selected.first;
                      // A fixed cost is usually paid by one member, a
                      // share by everyone.
                      for (final contributor in contributors) {
                        contributor.isIncluded = !_isFixed;
                      }
                      _splitEqually();
                    },
                  ),
                  const SizedBox(height: 16),
                ],
                if (_isFixed) ...[
                  TextField(
                    controller: _item,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 60,
                    decoration: const InputDecoration(
                      labelText: 'What For',
                      hintText: 'Broom',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _total,
                  autofocus: !widget.fixedCostsOn,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Total Amount',
                    prefixText: '৳ ',
                  ),
                  onChanged: (_) => _splitEqually(),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event_outlined),
                  title: const Text('Date'),
                  trailing: Text(
                    _dateText(_date),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onTap: _pickDate,
                ),
                const Divider(),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Contributors',
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _splitEqually,
                      icon: const Icon(Icons.balance_outlined, size: 18),
                      label: const Text('Split Equally'),
                    ),
                  ],
                ),
                for (final contributor in contributors)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Checkbox(
                          value: contributor.isIncluded,
                          onChanged: (isOn) {
                            contributor.isIncluded = isOn ?? false;
                            _splitEqually();
                          },
                        ),
                        Expanded(
                          child: Text(
                            contributor.member.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: contributor.isIncluded
                                  ? AppTheme.textPrimary
                                  : AppTheme.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 110,
                          child: TextField(
                            controller: contributor.amount,
                            enabled: contributor.isIncluded,
                            textAlign: TextAlign.end,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              isDense: true,
                              prefixText: '৳ ',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 28),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Contributions',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      '৳${_amountText(_contributed)} / '
                      '৳${_amountText(_totalValue)}',
                      style: TextStyle(
                        color: adds ? AppTheme.primary : AppTheme.danger,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
