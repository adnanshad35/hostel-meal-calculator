import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_meal_calculator/screens/balance_share.dart';
import 'package:hostel_meal_calculator/services/fixed_costs.dart';

void main() {
  const settlements = [
    MemberSettlement(
      id: 'a',
      name: 'A Member With A Very Long Name',
      mealBalance: 500,
      rent: 123000,
      billShare: 400,
      monthOnlyShare: 50,
    ),
    MemberSettlement(
      id: 'r',
      name: 'Rahim',
      mealBalance: -160.7,
      rent: 0,
      billShare: 0,
      monthOnlyShare: 50,
      paid: 150,
    ),
  ];

  Future<void> show(
    WidgetTester tester, {
    required bool rental,
    required bool extra,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: SingleChildScrollView(
          child: TotalPicture(
            hostelName: 'Green House',
            monthName: 'November 2026',
            settlements: settlements,
            showsRental: rental,
            showsExtra: extra,
          ),
        ),
      ),
    );
  }

  testWidgets('shows each cost and the total', (tester) async {
    await show(tester, rental: true, extra: true);

    expect(find.text('Rental'), findsOneWidget);
    expect(find.text('Extra'), findsOneWidget);
    expect(find.text('−৳160.7'), findsOneWidget);
    expect(find.text('+৳100'), findsOneWidget);
    expect(find.text('Pay ৳122950'), findsOneWidget);
    expect(find.text('Pay ৳61'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('has no column for a cost not in use', (tester) async {
    await show(tester, rental: false, extra: true);

    expect(find.text('Rental'), findsNothing);
    expect(find.text('Extra'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
