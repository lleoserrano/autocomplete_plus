import 'package:autocomplete_plus/autocomplete_plus.dart';
import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('example shows all autocomplete demos', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Fade and Floating (UserModel)'), findsOneWidget);
    expect(find.text('Floating (String)'), findsOneWidget);
    expect(find.text('Fade (String)'), findsOneWidget);
    expect(
      find.text('Fade and Floating Personalized (UserModel)'),
      findsOneWidget,
    );
    expect(find.text('Fade Big (String) BETA - do not use!'), findsOneWidget);
    expect(
      find.byWidgetPredicate((widget) => widget is AutoCompletePlus),
      findsNWidgets(5),
    );
  });
}
