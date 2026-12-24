import 'package:autocomplete_plus/autocomplete_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _City {
  _City(this.name);

  final String name;
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  TextDirection textDirection = TextDirection.ltr,
}) async {
  tester.view.physicalSize = const Size(800, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Directionality(
          textDirection: textDirection,
          child: Padding(padding: const EdgeInsets.all(24), child: child),
        ),
      ),
    ),
  );
  await tester.pump();
}

FadeInlineEditingController<String> _inline(WidgetTester tester) =>
    tester.widget<TextFormField>(find.byType(TextFormField)).controller!
        as FadeInlineEditingController<String>;

void main() {
  const options = ['apple', 'apricot', 'banana'];

  Iterable<String> syncOptions(TextEditingValue value) {
    if (value.text.isEmpty) {
      return const [];
    }
    return options.where((o) => o.startsWith(value.text));
  }

  group('ACP-2 criterion 1 single field', () {
    testWidgets('fade uses one TextFormField', (tester) async {
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      expect(find.byType(TextFormField), findsOneWidget);
    });
  });

  group('ACP-2 criterion 2 generic displayString', () {
    testWidgets('remainder uses displayStringForOption', (tester) async {
      final cities = [_City('Austin')];
      await _pump(
        tester,
        AutoCompletePlus<_City>.fadeAndFloating(
          optionsBuilder: (v) => v.text.isEmpty
              ? const []
              : cities.where((c) => c.name.startsWith(v.text)),
          displayStringForOption: (c) => c.name,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      await tester.enterText(find.byType(TextFormField), 'Au');
      await tester.pump();
      final inline =
          tester.widget<TextFormField>(find.byType(TextFormField)).controller!
              as FadeInlineEditingController<_City>;
      expect(inline.suggestionText, 'Austin');
      expect(inline.hasVisibleRemainder, isTrue);
    });
  });

  group('ACP-2 criterion 3 when remainder shows', () {
    testWidgets('hides when caret not at end', (tester) async {
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      final controller = _inline(tester);
      controller.value = const TextEditingValue(
        text: 'ap',
        selection: TextSelection.collapsed(offset: 1),
      );
      await tester.pump();
      expect(controller.hasVisibleRemainder, isFalse);
    });

    testWidgets('case insensitive prefix match', (tester) async {
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: (v) => v.text.isEmpty
              ? const <String>[]
              : <String>['Apple'].where(
                  (o) => o.toLowerCase().startsWith(v.text.toLowerCase()),
                ),
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      await tester.enterText(find.byType(TextFormField), 'ap');
      await tester.pump();
      expect(_inline(tester).hasVisibleRemainder, isTrue);
    });
  });

  group('ACP-2 criterion 4 typed-only form value', () {
    testWidgets('validator sees typed portion only', (tester) async {
      final formKey = GlobalKey<FormState>();
      String? seen;
      await _pump(
        tester,
        Form(
          key: formKey,
          child: AutoCompletePlus<String>.fade(
            optionsBuilder: syncOptions,
            fadeTextStyle: const TextStyle(color: Colors.grey),
            fieldDecoration: const InputDecoration(labelText: 'fruit'),
            fieldViewBuilder:
                (context, controller, focusNode, onSubmit, deco, max, min) {
                  return TextFormField(
                    controller: controller,
                    focusNode: focusNode,
                    decoration: deco,
                    validator: (v) {
                      seen = v;
                      return null;
                    },
                  );
                },
          ),
        ),
      );
      await tester.enterText(find.byType(TextFormField), 'ap');
      await tester.pump();
      formKey.currentState!.validate();
      expect(seen, 'ap');
    });
  });

  group('ACP-2 criterion 5 Enter accepts suggestion once', () {
    testWidgets('onSelected fires once per accept', (tester) async {
      var count = 0;
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
          onSelected: (_) => count++,
        ),
      );
      await tester.enterText(find.byType(TextFormField), 'app');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(count, 1);
      expect(_inline(tester).text, 'apple');
    });

    testWidgets('accept again after edit fires again', (tester) async {
      var count = 0;
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
          onSelected: (_) => count++,
        ),
      );
      await tester.enterText(find.byType(TextFormField), 'app');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.enterText(find.byType(TextFormField), 'ap');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(count, 2);
    });
  });

  group('ACP-2 criterion 6 Enter without suggestion', () {
    testWidgets('fadeAndFloating keeps text when list empty', (tester) async {
      await _pump(
        tester,
        AutoCompletePlus<String>.fadeAndFloating(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      await tester.enterText(find.byType(TextFormField), 'zzz');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(_inline(tester).text, 'zzz');
    });

    testWidgets('fadeAndFloating Enter selects keyboard-highlighted option', (
      tester,
    ) async {
      String? picked;
      await _pump(
        tester,
        AutoCompletePlus<String>.fadeAndFloating(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
          onSelected: (v) => picked = v,
        ),
      );
      await tester.enterText(find.byType(TextFormField), 'a');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(picked, 'apricot');
      expect(_inline(tester).text, 'apricot');
    });
  });

  group('ACP-2 criterion 7 selection bounds', () {
    testWidgets('selection cannot extend past typed text', (tester) async {
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      final controller = _inline(tester);
      await tester.enterText(find.byType(TextFormField), 'ap');
      await tester.pump();
      controller.value = controller.value.copyWith(
        selection: const TextSelection(baseOffset: 0, extentOffset: 99),
      );
      expect(
        controller.selection.end,
        lessThanOrEqualTo(controller.text.length),
      );
    });
  });

  group('ACP-2 criterion 8 stale async', () {
    testWidgets('old async result does not override newer text', (
      tester,
    ) async {
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: (v) async {
            if (v.text == 'a') {
              await Future<void>.delayed(const Duration(milliseconds: 80));
              return const <String>['apple'];
            }
            if (v.text == 'ap') {
              return const <String>['apricot'];
            }
            return const <String>[];
          },
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      final field = find.byType(TextFormField);
      await tester.enterText(field, 'a');
      await tester.pump();
      await tester.enterText(field, 'ap');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_inline(tester).suggestionText, 'apricot');
    });
  });

  group('ACP-2 criterion 9 RTL and multiline', () {
    testWidgets('multiline does not throw and shows remainder', (tester) async {
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
          maxLines: 3,
        ),
      );
      await tester.enterText(find.byType(TextFormField), 'ap');
      await tester.pump();
      expect(_inline(tester).hasVisibleRemainder, isTrue);
    });

    testWidgets('RTL keeps remainder after typed text', (tester) async {
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
        textDirection: TextDirection.rtl,
      );
      await tester.enterText(find.byType(TextFormField), 'ap');
      await tester.pump();
      expect(_inline(tester).hasVisibleRemainder, isTrue);
    });

    testWidgets('IME composing stays valid with visible remainder', (
      tester,
    ) async {
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      final controller = _inline(tester);
      await tester.enterText(find.byType(TextFormField), 'ap');
      await tester.pump();
      controller.value = const TextEditingValue(
        text: 'ap',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      );
      await tester.pump();
      expect(controller.value.isComposingRangeValid, isTrue);
      expect(controller.hasVisibleRemainder, isTrue);
    });
  });

  group('ACP-2 criterion 10 semantics', () {
    testWidgets('semantics value is typed text only', (tester) async {
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      await tester.enterText(find.byType(TextFormField), 'ap');
      await tester.pump();
      final semantics = tester.getSemantics(
        find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.value == 'ap',
        ),
      );
      expect(semantics.value, 'ap');
    });
  });

  group('ACP-2 criterion 11 custom fieldViewBuilder', () {
    testWidgets('custom builder receives inline fade controller', (
      tester,
    ) async {
      TextEditingController? received;
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
          fieldViewBuilder:
              (context, controller, focusNode, onSubmit, deco, max, min) {
                received = controller;
                return TextFormField(
                  controller: controller,
                  focusNode: focusNode,
                  decoration: deco,
                );
              },
        ),
      );
      expect(received, isA<FadeInlineEditingController<String>>());
      await tester.enterText(find.byType(TextFormField), 'ap');
      await tester.pump();
      expect(
        (received! as FadeInlineEditingController<String>).hasVisibleRemainder,
        isTrue,
      );
    });
  });

  group('ACP-2 criterion 13 sabotage', () {
    testWidgets('regression: Enter without suggestion keeps text', (
      tester,
    ) async {
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      await tester.enterText(find.byType(TextFormField), 'zzz');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(_inline(tester).text, 'zzz');
    });

    testWidgets('regression: Enter with remainder accepts full suggestion', (
      tester,
    ) async {
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      await tester.enterText(find.byType(TextFormField), 'app');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(_inline(tester).text, 'apple');
    });

    testWidgets('breaking prefix match hides remainder', (tester) async {
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      final controller = _inline(tester);
      await tester.enterText(find.byType(TextFormField), 'ap');
      await tester.pump();
      expect(controller.hasVisibleRemainder, isTrue);
      controller.value = controller.value.copyWith(
        text: 'ap',
        selection: const TextSelection.collapsed(offset: 1),
      );
      expect(controller.hasVisibleRemainder, isFalse);
    });
  });
}
