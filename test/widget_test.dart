import 'package:flutter_test/flutter_test.dart';
import 'package:auto_click_pro/main.dart';

void main() {
  testWidgets('AutoClick Pro app loads', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const AutoClickProApp());

    // Verify that the app title is present
    expect(find.text('AutoClick Pro'), findsOneWidget);
  });
}
