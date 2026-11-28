import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/error_messages.dart';
import '../services/fixed_costs.dart';
import '../services/month_only_cost_service.dart';
import '../services/monthly_calculator.dart';
import '../theme/app_theme.dart';

/// Adds or edits an Only for This Month cost: who paid, what for and
/// how much, all three required. Editing also offers Delete. Admins
/// only, while the month is open.
class MonthOnlyCostScreen extends StatefulWidget {
  const MonthOnlyCostScreen({
    super.key,
    required this.groupId,
    required this.monthKey,
    required this.members,
    this.cost,
  });

  final String groupId;

  /// The month it belongs to (`YYYY-MM`).
  final String monthKey;
  final List<CalcMember> members;

  /// The cost being edited; null for a new one.
  final MonthOnlyCost? cost;

  @override
  State<MonthOnlyCostScreen> createState() => _MonthOnlyCostScreenState();
}

class _MonthOnlyCostScreenState extends State<MonthOnlyCostScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _item = TextEditingController(text: widget.cost?.item ?? '');
  late final _amount = TextEditingController(
    text: widget.cost == null ? '' : _text(widget.cost!.amount),
  );

  /// Kept only when they are still a member.
  late String? _memberId =
      widget.members.any((member) => member.id == widget.cost?.memberId)
      ? widget.cost!.memberId
      : null;

  bool _isSaving = false;

  bool get _isEditing => widget.cost != null;

  static String _text(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toString();

  @override
  void dispose() {
    _item.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String fallback) async {
    if (!await ensureHostelEditable(context, widget.groupId)) return;
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _isSaving = true);
    try {
      await action();
      navigator.pop();
    } on FirebaseException catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(saveErrorMessage(error, fallback: fallback))),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final member = widget.members.firstWhere(
      (member) => member.id == _memberId,
    );
    final amount = double.parse(_amount.text.trim());
    final previous = widget.cost;

    // Nothing changed: nothing to save or record.
    if (previous != null &&
        previous.memberId == member.id &&
        previous.item == _item.text.trim() &&
        previous.amount == amount) {
      Navigator.of(context).pop();
      return;
    }

    await _run(
      () => MonthOnlyCostService.save(
        groupId: widget.groupId,
        monthKey: widget.monthKey,
        memberId: member.id,
        memberName: member.name,
        item: _item.text,
        amount: amount,
        previous: previous,
      ),
      'Unable to save it.',
    );
  }

  Future<void> _delete() async {
    final cost = widget.cost!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete ${cost.item}?'),
        content: Text(
          '৳${_text(cost.amount)} paid by ${cost.memberName}. It is '
          'recorded in Accountability.',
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

    await _run(
      () => MonthOnlyCostService.delete(
        groupId: widget.groupId,
        monthKey: widget.monthKey,
        cost: cost,
      ),
      'Unable to delete it.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Cost' : 'Only for This Month'),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Delete',
              onPressed: _isSaving ? null : _delete,
              icon: const Icon(Icons.delete_outline, color: AppTheme.danger),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            DropdownButtonFormField<String>(
              initialValue: _memberId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Contributor'),
              items: [
                for (final member in widget.members)
                  DropdownMenuItem(
                    value: member.id,
                    child: Text(member.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: _isSaving
                  ? null
                  : (id) => setState(() => _memberId = id),
              validator: (id) => id == null ? 'Choose who paid.' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _item,
              enabled: !_isSaving,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'What For',
                hintText: 'Broom',
                counterText: '',
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter what it was for.'
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _amount,
              enabled: !_isSaving,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: '৳ ',
              ),
              validator: (value) {
                final amount = double.tryParse(value?.trim() ?? '');
                if (amount == null || amount <= 0) {
                  return 'Enter the amount.';
                }
                return null;
              },
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _isSaving ? null : _save,
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
