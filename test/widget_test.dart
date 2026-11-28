import 'package:flutter_test/flutter_test.dart';
import 'package:ahiska_koye_donus/main.dart';

void main() {
  testWidgets('AhiskaApp boots into 1944 story onboarding', (WidgetTester tester) async {
    await tester.pumpWidget(const AhiskaApp(startTicker: false, enablePersistence: false));
    await tester.pump();
    expect(find.textContaining('1944'), findsWidgets);
  });
}
