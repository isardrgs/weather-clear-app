import 'package:aerea_weather/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('AereaApp builds', (WidgetTester tester) async {
    await tester.pumpWidget(const AereaApp());
    expect(find.byType(AereaApp), findsOneWidget);
  });
}
