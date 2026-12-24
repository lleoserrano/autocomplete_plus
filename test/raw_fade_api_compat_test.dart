import 'package:autocomplete_plus/autocomplete_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'editable_test_helpers.dart';

/// [RawFadeAutoComplete] used directly, with the 0.0.1 parameter list.
class _Subclass extends RawFadeAutoComplete<String> {
  _Subclass({
    required TypeAutoComplete type,
    required super.fadeController,
    required super.textEditingController,
    required super.focusNode,
  }) : super(
         rawKey: GlobalKey(),
         optionsViewOpenDirection: OptionsViewOpenDirection.down,
         optionsBuilder: (value) =>
             value.text.isEmpty ? const <String>[] : const ['apple'],
         decoration: const InputDecoration(),
         fieldViewBuilder:
             (_, controller, focusNode, submit, decoration, _, _) =>
                 TextFormField(
                   controller: controller,
                   focusNode: focusNode,
                   onFieldSubmitted: (_) => submit(),
                   decoration: decoration,
                 ),
         fadeTextStyle: const TextStyle(),
         typeAutoComplete: type,
         displayStringForOption: (option) => option,
         onSelected: (_) {},
         optionsMaxHeight: 200,
       );
}

void main() {
  for (final type in TypeAutoComplete.values) {
    // The caller's own controller cannot draw the inline suggestion.
    testWidgets('direct use with an ordinary controller, ${type.name}', (
      tester,
    ) async {
      final controller = TextEditingController();
      final fadeController = TextEditingController();
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(fadeController.dispose);
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: _Subclass(
              type: type,
              fadeController: fadeController,
              textEditingController: controller,
              focusNode: focusNode,
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextFormField), 'ap');
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsOneWidget);
      expect(hasPaintedRemainder(tester), isFalse);
      expect(fadeController.text, 'apple');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(controller.text, 'apple');
    });
  }
}
