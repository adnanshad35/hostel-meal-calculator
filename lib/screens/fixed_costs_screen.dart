import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/activity_log.dart';
import '../services/error_messages.dart';
import '../services/fixed_costs.dart';
import '../services/monthly_calculator.dart';
import '../theme/app_theme.dart';

/// Lets an admin enter each member's rent and the month's shared bills.
class FixedCostsScreen extends StatefulWidget {
  const FixedCostsScreen({
    super.key,
    required this.groupId,
    required this.month,
    required this.monthName,
    required this.members,
    required this.rents,
    required this.bills,
    required this.minimumMeals,
    required this.shopDue,
  });

  final String groupId;
  final DateTime month;
  final String monthName;
  final List<CalcMember> members;
  final Map<String, double> rents;
  final List<SharedBill> bills;

  /// Saved alongside the costs because the monthly settings document
  /// must always carry them.
  final double minimumMeals;
  final double shopDue;

  @override
  State<FixedCostsScreen> createState() => _FixedCostsScreenState();
}

class _BillRow {
  _BillRow({String name = '', String amount = ''})
    : name = TextEditingController(text: name),
      amount = TextEditingController(text: amount);

  final TextEditingController name;
  final TextEditingController amount;

  void dispose() {
    name.dispose();
    amount.dispose();
  }
}

class _FixedCostsScreenState extends State<FixedCostsScreen> {
  static const _suggestedBills = ['Wi-Fi', 'Electricity', 'Chef'];

  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _rentControllers;
  final List<_BillRow> _billRows = [];

  bool _isSaving = false;

  CollectionReference<Map<String, dynamic>> get _monthlySettings =>
      FirebaseFirestore.instance
          .collection('groups')
          .doc(widget.groupId)
          .collection('monthlySettings');

  @override
  void initState() {
    super.initState();

    _rentControllers = {
      for (final member in widget.members)
        member.id: TextEditingController(
          text: _numberText(widget.rents[member.id]),
        ),
    };

    if (widget.bills.isEmpty) {
      for (final name in _suggestedBills) {
        _billRows.add(_BillRow(name: name));
      }
    } else {
      for (final bill in widget.bills) {
        _billRows.add(
          _BillRow(name: bill.name, amount: _numberText(bill.amount)),
        );
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _rentControllers.values) {
      controller.dispose();
    }
    for (final row in _billRows) {
      row.dispose();
    }
    super.dispose();
  }

  static String _numberText(double? value) {
    if (value == null || value <= 0) return '';
    return value % 1 == 0 ? value.toInt().toString() : value.toString();
  }

  /// Empty means zero; anything else must be a number that is not
  /// negative.
  static String? _validateAmount(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;

    final amount = double.tryParse(text);
    if (amount == null || amount < 0) return 'Enter a valid amount.';
    return null;
  }

  static String _text(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(2);

  static double _amount(TextEditingController controller) {
    return double.tryParse(controller.text.trim()) ?? 0;
  }

  /// What changed, for the hostel's history: each bill added, removed
  /// or changed, and the rent.
  List<String> _changes(
    Map<String, double> rents,
    List<Map<String, dynamic>> bills,
  ) {
    final before = {for (final bill in widget.bills) bill.name: bill.amount};
    final after = {
      for (final bill in bills)
        bill['name'] as String: bill['amount'] as double,
    };
    final rentTotal = rents.values.fold<double>(0, (a, b) => a + b);

    return [
      for (final entry in after.entries)
        if (!before.containsKey(entry.key))
          'Added ${entry.key} ৳${_text(entry.value)}'
        else if (before[entry.key] != entry.value)
          '${entry.key} ৳${_text(before[entry.key]!)} → ৳${_text(entry.value)}',
      for (final name in before.keys)
        if (!after.containsKey(name)) 'Removed $name',
      if (!_sameRents(rents, widget.rents)) 'Rent ৳${_text(rentTotal)}',
    ];
  }

  static bool _sameRents(Map<String, double> a, Map<String, double> b) =>
      a.length == b.length &&
      a.entries.every((entry) => b[entry.key] == entry.value);

  /// [changes] joined, within what the history keeps.
  static String _limited(List<String> changes) {
    final text = changes.join(' · ');
    return text.length <= 380 ? text : '${text.substring(0, 377)}...';
  }

  void _addBillRow() {
    setState(() => _billRows.add(_BillRow()));
  }

  void _removeBillRow(_BillRow row) {
    setState(() => _billRows.remove(row));
    // Disposed after the frame so the field is gone before its
    // controller is.
    WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final rents = <String, double>{
      for (final entry in _rentControllers.entries)
        if (_amount(entry.value) > 0) entry.key: _amount(entry.value),
    };

    // Rows without an amount are left out.
    final bills = [
      for (final row in _billRows)
        if (_amount(row.amount) > 0)
          SharedBill(
            name: row.name.text.trim(),
            amount: _amount(row.amount),
          ).toData(),
    ];

    setState(() => _isSaving = true);

    try {
      final monthKey = MonthlyCalculator.monthKey(widget.month);

      final batch = FirebaseFirestore.instance.batch()
        ..set(_monthlySettings.doc(monthKey), {
          'rents': rents,
          'sharedBills': bills,
          'minimumMeals': widget.minimumMeals,
          'shopDue': widget.shopDue,
          'monthKey': monthKey,
          'updatedBy': FirebaseAuth.instance.currentUser!.uid,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

      // Recorded in Accountability when something changed, since it
      // changes every member's fixed costs.
      final changes = _changes(rents, bills);
      if (changes.isNotEmpty) {
        ActivityLog.addTo(
          batch,
          widget.groupId,
          kind: ActivityKind.fixedCostsSet,
          day: monthKey,
          details: _limited(changes),
        );
      }

      await batch.commit();

      if (!mounted) return;
      Navigator.of(context).pop();
    } on FirebaseException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saveErrorMessage(error, fallback: 'Unable to save rent and bills.'),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Rental & Extra Cost')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Text(widget.monthName, style: textTheme.titleLarge),
            const SizedBox(height: 20),

            // ─── Rent ───
            Text('Rent', style: textTheme.titleMedium),
            const SizedBox(height: 12),
            if (widget.members.isEmpty)
              const Text('No members were found.')
            else
              for (final member in widget.members) ...[
                TextFormField(
                  controller: _rentControllers[member.id],
                  enabled: !_isSaving,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: member.name,
                    prefixText: '৳ ',
                  ),
                  validator: _validateAmount,
                ),
                const SizedBox(height: 12),
              ],
            const SizedBox(height: 12),

            // ─── Shared bills ───
            Text('Shared Bills', style: textTheme.titleMedium),
            const SizedBox(height: 12),
            for (final row in _billRows) ...[
              Row(
                key: ObjectKey(row),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: TextFormField(
                      controller: row.name,
                      enabled: !_isSaving,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Bill'),
                      validator: (value) {
                        final hasAmount = _amount(row.amount) > 0;
                        if (hasAmount &&
                            (value == null || value.trim().isEmpty)) {
                          return 'Enter a name.';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 4,
                    child: TextFormField(
                      controller: row.amount,
                      enabled: !_isSaving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Amount',
                        prefixText: '৳ ',
                      ),
                      validator: _validateAmount,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove bill',
                    onPressed: _isSaving ? null : () => _removeBillRow(row),
                    icon: const Icon(
                      Icons.close,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _isSaving ? null : _addBillRow,
                icon: const Icon(Icons.add),
                label: const Text('Add Another Bill'),
              ),
            ),
            const SizedBox(height: 24),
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
