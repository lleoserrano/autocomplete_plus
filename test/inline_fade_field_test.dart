import 'package:autocomplete_plus/autocomplete_plus.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'editable_test_helpers.dart';

/// The field with a suggestion must still behave like a plain text field.
void main() {
  Iterable<String> options(TextEditingValue value) => value.text.isEmpty
      ? const []
      : const ['apple', 'apricot'].where((o) => o.startsWith(value.text));

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(padding: const EdgeInsets.all(24), child: child),
        ),
      ),
    );
    await tester.pump();
  }

  Widget fade({FormFieldValidator<String>? validator, Widget? suffixIcon}) =>
      AutoCompletePlus<String>.fade(
        optionsBuilder: options,
        fadeTextStyle: const TextStyle(color: Colors.grey),
        fieldViewBuilder: (_, controller, focusNode, onSubmit, _, _, _) =>
            TextFormField(
              controller: controller,
              focusNode: focusNode,
              onFieldSubmitted: (_) => onSubmit(),
              validator: validator,
              autovalidateMode: AutovalidateMode.always,
              decoration: InputDecoration(
                labelText: 'Fruit',
                hintText: 'Type here',
                helperText: 'Any fruit',
                suffixIcon: suffixIcon,
              ),
            ),
      );

  Widget plain({FormFieldValidator<String>? validator, Widget? suffixIcon}) =>
      TextFormField(
        validator: validator,
        autovalidateMode: AutovalidateMode.always,
        decoration: InputDecoration(
          labelText: 'Fruit',
          hintText: 'Type here',
          helperText: 'Any fruit',
          suffixIcon: suffixIcon,
        ),
      );

  /// Every semantics node below the scaffold body, without ids or geometry.
  List<String> semanticsOf(WidgetTester tester) {
    final lines = <String>[];
    void visit(SemanticsNode node) {
      final SemanticsData data = node.getSemanticsData();
      final actions = [
        for (final action in SemanticsAction.values)
          if (data.hasAction(action)) action.name,
      ];
      lines.add(
        'value=${data.value} label=${data.label} hint=${data.hint} '
        'selection=${data.textSelection} flags=${data.flagsCollection.toStrings()} tooltip=${data.tooltip} '
        'validation=${data.validationResult} actions=$actions',
      );
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(tester.getSemantics(find.byType(Scaffold)));
    return lines;
  }

  Future<List<String>> typedSemantics(WidgetTester tester, Widget field) async {
    await pump(tester, field);
    await tester.enterText(find.byType(TextFormField), 'ap');
    await tester.pumpAndSettle();
    return semanticsOf(tester);
  }

  for (final (String name, FormFieldValidator<String>? validator) in [
    ('helper text', null),
    ('validator error', (String? _) => 'Not ripe'),
  ]) {
    testWidgets('semantics match a plain field with $name', (tester) async {
      final handle = tester.ensureSemantics();
      Widget clear() => IconButton(
        tooltip: 'Clear',
        onPressed: () {},
        icon: const Icon(Icons.clear),
      );
      final expected = await typedSemantics(
        tester,
        plain(validator: validator, suffixIcon: clear()),
      );
      await tester.pumpWidget(const SizedBox());
      final actual = await typedSemantics(
        tester,
        fade(validator: validator, suffixIcon: clear()),
      );
      expect(paintedRemainder(tester), 'ple');
      expect(expected.join(), allOf(contains('value=ap '), contains('Clear')));
      expect(expected.join(), contains('setText'));
      expect(expected.join(), contains('setSelection'));
      // Flutter offers these two because laid out text follows the caret.
      // They do nothing: see the next test.
      final withoutForward = [
        for (final line in actual)
          line
              .replaceAll('moveCursorForwardByCharacter, ', '')
              .replaceAll('moveCursorForwardByWord, ', ''),
      ];
      expect(withoutForward, expected);
      handle.dispose();
    });
  }

  testWidgets('screen reader cannot move the cursor into the remainder', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester, fade());
    await tester.enterText(find.byType(TextFormField), 'ap');
    await tester.pumpAndSettle();
    final node = tester.getSemantics(find.byType(EditableText));
    for (final action in [
      SemanticsAction.moveCursorForwardByCharacter,
      SemanticsAction.moveCursorForwardByWord,
    ]) {
      node.owner!.performAction(node.id, action, false);
      await tester.pumpAndSettle();
      expect(
        editableController(tester).selection,
        const TextSelection.collapsed(offset: 2),
      );
    }
    handle.dispose();
  });

  testWidgets('screen reader can replace the text', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, fade());
    await tester.enterText(find.byType(TextFormField), 'ap');
    await tester.pumpAndSettle();
    final node = tester.getSemantics(find.byType(EditableText));
    node.owner!.performAction(node.id, SemanticsAction.setText, 'apr');
    await tester.pumpAndSettle();
    expect(editableController(tester).text, 'apr');
    expect(paintedRemainder(tester), 'icot');
    handle.dispose();
  });

  testWidgets('tap and double tap on the remainder stay in the typed text', (
    tester,
  ) async {
    await pump(tester, fade());
    await tester.enterText(find.byType(TextFormField), 'ap');
    await tester.pumpAndSettle();
    final render = tester.allRenderObjects.whereType<RenderEditable>().single;
    Offset at(int offset) => render.localToGlobal(
      render.getLocalRectForCaret(TextPosition(offset: offset)).center,
    );
    // Between the two last letters of the drawn "ple".
    await tester.tapAt(at(4));
    await tester.pumpAndSettle(kDoubleTapTimeout);
    final controller = editableController(tester);
    expect(controller.selection, const TextSelection.collapsed(offset: 2));
    expect(paintedRemainder(tester), 'ple');

    await tester.tapAt(at(4));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(at(4));
    await tester.pumpAndSettle();
    expect(controller.selection.start, greaterThanOrEqualTo(0));
    expect(controller.selection.end, lessThanOrEqualTo(2));
    expect(controller.text, 'ap');
  });

  testWidgets('copy after select all copies only the typed text', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pump(tester, fade());
    await tester.enterText(find.byType(TextFormField), 'ap');
    await tester.pumpAndSettle();
    expect(paintedRemainder(tester), 'ple');
    for (final key in [LogicalKeyboardKey.keyA, LogicalKeyboardKey.keyC]) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pump();
    }
    expect(
      editableController(tester).selection,
      const TextSelection(baseOffset: 0, extentOffset: 2),
    );
    expect(copied, 'ap');
  });

  testWidgets('composing text is drawn underlined, the remainder is not', (
    tester,
  ) async {
    await pump(tester, fade());
    await tester.showKeyboard(find.byType(TextFormField));
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'ap',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      ),
    );
    await tester.pumpAndSettle();
    final render = tester.allRenderObjects.whereType<RenderEditable>().single;
    final underlined = <String>[];
    final other = <String>[];
    render.text!.visitChildren((span) {
      final text = (span as TextSpan).text ?? '';
      if (text.isNotEmpty) {
        (span.style?.decoration == TextDecoration.underline
                ? underlined
                : other)
            .add(text);
      }
      return true;
    });
    expect(underlined, ['ap']);
    expect(other, ['ple']);
  });

  testWidgets('setting the text in code keeps the plain field selection', (
    tester,
  ) async {
    await pump(tester, fade());
    final plainController = TextEditingController()..text = 'ap';
    addTearDown(plainController.dispose);
    final controller = editableController(tester)..text = 'ap';
    expect(controller.selection, plainController.selection);
    await tester.showKeyboard(find.byType(TextFormField));
    await tester.pumpAndSettle();
    expect(controller.selection, const TextSelection.collapsed(offset: 2));
  });
}
