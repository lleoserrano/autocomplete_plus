import 'package:autocomplete_plus/autocomplete_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Compile-time check: [RawFadeAutoComplete] without [inlineFadeController].
void main() {
  testWidgets('RawFadeAutoComplete optional inlineFadeController', (
    tester,
  ) async {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    final fadeController = TextEditingController();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);
    addTearDown(fadeController.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RawFadeAutoComplete<String>(
            rawKey: GlobalKey(),
            optionsViewOpenDirection: OptionsViewOpenDirection.down,
            optionsBuilder: (_) => const <String>[],
            decoration: const InputDecoration(),
            fieldViewBuilder:
                (context, c, f, submit, deco, max, min) => TextFormField(
                  controller: c,
                  focusNode: f,
                  decoration: deco,
                ),
            fadeTextStyle: const TextStyle(),
            fadeController: fadeController,
            typeAutoComplete: TypeAutoComplete.floating,
            displayStringForOption: (s) => s,
            onSelected: (_) {},
            optionsMaxHeight: 200,
            textEditingController: controller,
            focusNode: focusNode,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(TextFormField), findsOneWidget);
  });
}