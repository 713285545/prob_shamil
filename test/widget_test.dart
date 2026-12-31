import 'package:flutter_test/flutter_test.dart';
import 'package:prob_shamil/core/app.dart';

void main() {
  testWidgets('Dashboard loads successfully', (WidgetTester tester) async {
    await tester.pumpWidget(const SmartAccountApp());

    expect(find.text('المحاسب الذكي برو'), findsOneWidget);
    expect(find.text('الحسابات الرئيسية'), findsOneWidget);
  });
}

