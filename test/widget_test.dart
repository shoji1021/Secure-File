import 'package:flutter_test/flutter_test.dart';
import 'package:calc_vault/main.dart';

void main() {
  testWidgets('Calculator app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const CalcVaultApp());
    expect(find.byType(CalcVaultApp), findsOneWidget);
  });
}
