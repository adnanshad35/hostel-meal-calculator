import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../services/fixed_costs.dart';
import '../services/monthly_calculator.dart';
import '../theme/app_theme.dart';

/// Shows the month's balance as a picture, ready to share to WhatsApp,
/// Messenger and the like. Made on the phone; nothing is saved.
Future<void> showBalanceShare(
  BuildContext context, {
  required String hostelName,
  required String monthName,
  required MonthlyCalculation result,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ShareDialog(
      title: 'Share Balance',
      fileName: 'HostelMate $monthName',
      picture: _BalancePicture(
        hostelName: hostelName,
        monthName: monthName,
        result: result,
      ),
    ),
  );
}

/// Shows the Total Calculation as a picture: each member's meals,
/// rental and extra, and what they pay or get in all.
Future<void> showTotalShare(
  BuildContext context, {
  required String hostelName,
  required String monthName,
  required List<MemberSettlement> settlements,
  required bool showsRental,
  required bool showsExtra,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ShareDialog(
      title: 'Share Total Calculation',
      fileName: 'HostelMate Total $monthName',
      picture: TotalPicture(
        hostelName: hostelName,
        monthName: monthName,
        settlements: settlements,
        showsRental: showsRental,
        showsExtra: showsExtra,
      ),
    ),
  );
}

class _ShareDialog extends StatefulWidget {
  const _ShareDialog({
    required this.title,
    required this.fileName,
    required this.picture,
  });

  final String title;

  /// Without the ".png".
  final String fileName;
  final Widget picture;

  @override
  State<_ShareDialog> createState() => _ShareDialogState();
}

class _ShareDialogState extends State<_ShareDialog> {
  final _pictureKey = GlobalKey();
  bool _isSharing = false;

  Future<void> _share() async {
    setState(() => _isSharing = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final boundary =
          _pictureKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) throw StateError('No picture');

      final fileName = '${widget.fileName}.png'.replaceAll(' ', '_');
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              data.buffer.asUint8List(),
              mimeType: 'image/png',
              name: fileName,
            ),
          ],
          fileNameOverrides: [fileName],
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Unable to share the picture.')),
      );
      if (mounted) setState(() => _isSharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      contentPadding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
      title: Text(widget.title),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: RepaintBoundary(key: _pictureKey, child: widget.picture),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSharing ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _isSharing ? null : _share,
          icon: _isSharing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.share_outlined),
          label: const Text('Share'),
        ),
      ],
    );
  }
}

/// The picture itself: a fixed width, so it looks the same on every
/// phone.
class _BalancePicture extends StatelessWidget {
  const _BalancePicture({
    required this.hostelName,
    required this.monthName,
    required this.result,
  });

  final String hostelName;
  final String monthName;
  final MonthlyCalculation result;

  static const double _width = 390;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withNoTextScaling(
      child: Material(
        color: AppTheme.surface,
        child: SizedBox(
          width: _width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                decoration: const BoxDecoration(
                  gradient: AppTheme.heroGradient,
                ),
                child: Column(
                  children: [
                    if (hostelName.isNotEmpty)
                      Text(
                        hostelName,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      '$monthName Balance',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.accent,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Created on ${_date(DateTime.now())}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _Stat(
                          label: 'Meal Rate',
                          value: '৳${result.mealRate.toStringAsFixed(2)}',
                        ),
                        _Stat(
                          label: 'Total Meals',
                          value: _number(result.totalMealNumber),
                        ),
                        _Stat(
                          label: 'Total Cost',
                          value: '৳${_number(result.totalExpense)}',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const _Row(
                name: 'Member',
                meals: 'Meals',
                cost: 'Meal Cost',
                paid: 'Paid',
                balance: 'Balance',
                isHeader: true,
              ),
              for (final (index, member) in result.members.indexed)
                _Row(
                  name: member.name,
                  meals: _number(member.mealNumber),
                  // Taken from the rounded figures, so each row adds up.
                  cost: '৳${member.spending.round() - member.finalBalance}',
                  paid: '৳${member.spending.round()}',
                  balance: member.finalBalance < 0
                      ? 'Pay ৳${-member.finalBalance}'
                      : member.finalBalance > 0
                      ? 'Get ৳${member.finalBalance}'
                      : 'Settled',
                  balanceColor: member.finalBalance < 0
                      ? AppTheme.danger
                      : member.finalBalance > 0
                      ? AppTheme.primary
                      : AppTheme.textSecondary,
                  isShaded: index.isOdd,
                ),
              const Padding(
                padding: EdgeInsets.fromLTRB(18, 10, 18, 12),
                child: Text(
                  'Made with HostelMate',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _months = [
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

  /// "12 Nov 2026".
  static String _date(DateTime day) =>
      '${day.day} ${_months[day.month - 1]} ${day.year}';

  static String _number(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(1);
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.name,
    required this.meals,
    required this.cost,
    required this.paid,
    required this.balance,
    this.balanceColor = AppTheme.textPrimary,
    this.isHeader = false,
    this.isShaded = false,
  });

  final String name;
  final String meals;
  final String cost;
  final String paid;
  final String balance;
  final Color balanceColor;
  final bool isHeader;
  final bool isShaded;

  @override
  Widget build(BuildContext context) {
    TextStyle style([Color color = AppTheme.textPrimary]) => TextStyle(
      color: isHeader ? AppTheme.textSecondary : color,
      fontSize: isHeader ? 11.5 : 13,
      fontWeight: isHeader ? FontWeight.w700 : FontWeight.w600,
    );

    return Container(
      color: isHeader || isShaded ? AppTheme.surfaceSoft : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style(),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(meals, textAlign: TextAlign.right, style: style()),
          ),
          Expanded(
            flex: 3,
            child: Text(cost, textAlign: TextAlign.right, style: style()),
          ),
          Expanded(
            flex: 3,
            child: Text(paid, textAlign: TextAlign.right, style: style()),
          ),
          Expanded(
            flex: 4,
            child: Text(
              balance,
              textAlign: TextAlign.right,
              style: style(balanceColor).copyWith(
                fontWeight: isHeader ? FontWeight.w700 : FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The Total Calculation picture. Only the costs in use have a column.
/// The columns are narrow, so they carry signs; the total has room for
/// "Pay" and "Get".
class TotalPicture extends StatelessWidget {
  const TotalPicture({
    super.key,
    required this.hostelName,
    required this.monthName,
    required this.settlements,
    required this.showsRental,
    required this.showsExtra,
  });

  final String hostelName;
  final String monthName;
  final List<MemberSettlement> settlements;
  final bool showsRental;
  final bool showsExtra;

  /// "+৳160.7", "−৳50" or "৳0".
  static String _signed(double amount) {
    var text = amount.abs().toStringAsFixed(1);
    if (text.endsWith('.0')) text = text.substring(0, text.length - 2);
    if (text == '0') return '৳0';
    return amount > 0 ? '+৳$text' : '−৳$text';
  }

  Widget _row(
    String name,
    List<String> figures,
    String total, {
    Color totalColor = AppTheme.textPrimary,
    bool isHeader = false,
    bool isShaded = false,
  }) {
    final style = TextStyle(
      color: isHeader ? AppTheme.textSecondary : AppTheme.textPrimary,
      fontSize: isHeader ? 11.5 : 13,
      fontWeight: isHeader ? FontWeight.w700 : FontWeight.w600,
    );
    Widget cell(String value, int flex, TextStyle style) => Expanded(
      flex: flex,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Text(value, style: style),
      ),
    );

    return Container(
      color: isHeader || isShaded ? AppTheme.surfaceSoft : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          for (final figure in figures) cell(figure, 3, style),
          cell(
            total,
            4,
            style.copyWith(
              color: isHeader ? AppTheme.textSecondary : totalColor,
              fontWeight: isHeader ? FontWeight.w700 : FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withNoTextScaling(
      child: Material(
        color: AppTheme.surface,
        child: SizedBox(
          width: _BalancePicture._width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                decoration: const BoxDecoration(
                  gradient: AppTheme.heroGradient,
                ),
                child: Column(
                  children: [
                    if (hostelName.isNotEmpty)
                      Text(
                        hostelName,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      '$monthName Total Calculation',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.accent,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Created on ${_BalancePicture._date(DateTime.now())}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              _row(
                'Member',
                ['Meals', if (showsRental) 'Rental', if (showsExtra) 'Extra'],
                'Total',
                isHeader: true,
              ),
              for (final (index, member) in settlements.indexed)
                _row(
                  member.name,
                  [
                    _signed(member.mealBalance),
                    // A dash for someone left out of that cost.
                    if (showsRental)
                      member.rentalOff ? '—' : _signed(-member.rentalTotal),
                    if (showsExtra)
                      member.extraOff && member.paid == 0
                          ? '—'
                          : _signed(-member.monthOnly),
                  ],
                  member.finalTotal < 0
                      ? 'Pay ৳${-member.finalTotal}'
                      : member.finalTotal > 0
                      ? 'Get ৳${member.finalTotal}'
                      : 'Settled',
                  totalColor: member.finalTotal < 0
                      ? AppTheme.danger
                      : member.finalTotal > 0
                      ? AppTheme.primary
                      : AppTheme.textSecondary,
                  isShaded: index.isOdd,
                ),
              const Padding(
                padding: EdgeInsets.fromLTRB(18, 10, 18, 12),
                child: Text(
                  'Made with HostelMate',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
