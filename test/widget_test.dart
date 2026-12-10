import 'package:aerea_weather/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('WeatherClearApp builds', (WidgetTester tester) async {
    await tester.pumpWidget(const WeatherClearApp());
    expect(find.byType(WeatherClearApp), findsOneWidget);
  });
}
