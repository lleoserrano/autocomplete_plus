import 'dart:async';

import 'package:autocomplete_plus/autocomplete_plus.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'editable_test_helpers.dart';

/// What the field draws, what Enter does and when options are requested must
/// agree.
void main() {
  const grey = TextStyle(color: Colors.grey);
  final field = find.byType(TextFormField);

  Iterable<String> startsWith(TextEditingValue value) => value.text.isEmpty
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

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(field, text);
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  testWidgets('fade: Enter with the caret in the middle keeps the text', (
    tester,
  ) async {
    final picked = <String>[];
    await pump(
      tester,
      AutoCompletePlus<String>.fade(
        optionsBuilder: startsWith,
        fadeTextStyle: grey,
        onSelected: picked.add,
      ),
    );
    await type(tester, 'ap');
    final controller = editableController(tester);
    controller.selection = const TextSelection.collapsed(offset: 1);
    await tester.pumpAndSettle();
    expect(hasPaintedRemainder(tester), isFalse);
    await submit(tester);
    expect(controller.text, 'ap');
    expect(picked, isEmpty);
  });

  testWidgets('fade: Enter with an option that is not drawn keeps the text', (
    tester,
  ) async {
    final picked = <String>[];
    await pump(
      tester,
      AutoCompletePlus<String>.fade(
        optionsBuilder: (value) => value.text.isEmpty
            ? const []
            : const ['apple'].where((o) => o.contains(value.text)),
        fadeTextStyle: grey,
        onSelected: picked.add,
      ),
    );
    await type(tester, 'pp');
    expect(hasPaintedRemainder(tester), isFalse);
    await submit(tester);
    expect(editableController(tester).text, 'pp');
    expect(picked, isEmpty);
  });

  testWidgets('optionsBuilder runs once per text change', (tester) async {
    final calls = <String>[];
    late StateSetter rebuild;
    var suffix = '';
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return AutoCompletePlus<String>.fadeAndFloating(
            optionsBuilder: (value) {
              calls.add(value.text);
              // For example a loading flag in the parent.
              setState(() {});
              return startsWith(value);
            },
            fadeTextStyle: grey,
            // A new closure on every build.
            displayStringForOption: (option) => '$option$suffix',
          );
        },
      ),
    );
    await type(tester, 'a');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      rebuild(() {});
      await tester.pump();
    }
    // The first call comes from the field getting focus.
    expect(calls, ['', 'a']);
    expect(paintedRemainder(tester), 'pricot');
    rebuild(() => suffix = '!');
    await tester.pump();
    expect(paintedRemainder(tester), 'pricot!');
    expect(calls, ['', 'a']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a result for older text is dropped while a newer one loads', (
    tester,
  ) async {
    final picked = <String>[];
    final pending = <String, Completer<Iterable<String>>>{};
    await pump(
      tester,
      AutoCompletePlus<String>.fadeAndFloating(
        optionsBuilder: (value) =>
            (pending[value.text] ??= Completer<Iterable<String>>()).future,
        fadeTextStyle: grey,
        onSelected: picked.add,
      ),
    );
    await type(tester, 'a');
    pending['a']!.complete(['apple', 'apricot']);
    await tester.pumpAndSettle();
    await type(tester, 'apr');
    await type(tester, 'ap');
    pending['apr']!.complete(['apricot']);
    await tester.pumpAndSettle();
    expect(paintedRemainder(tester), 'ple');
    await submit(tester);
    expect(picked, ['apple']);
  });

  testWidgets('arrow keys and then a late result keep the highlight', (
    tester,
  ) async {
    final pending = <String, Completer<Iterable<String>>>{};
    final picked = <String>[];
    await pump(
      tester,
      AutoCompletePlus<String>.fadeAndFloating(
        optionsBuilder: (value) =>
            (pending[value.text] ??= Completer<Iterable<String>>()).future,
        fadeTextStyle: grey,
        onSelected: picked.add,
      ),
    );
    await type(tester, 'a');
    pending['a']!.complete(['apple', 'apricot']);
    await tester.pumpAndSettle();
    await type(tester, 'ap');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    pending['ap']!.complete(['apple', 'apricot']);
    await tester.pumpAndSettle();
    expect(paintedRemainder(tester), 'ricot');
    await submit(tester);
    expect(picked, ['apricot']);
  });

  testWidgets('Escape hides the list and the remainder until it reopens', (
    tester,
  ) async {
    final picked = <String>[];
    await pump(
      tester,
      AutoCompletePlus<String>.fadeAndFloating(
        optionsBuilder: startsWith,
        fadeTextStyle: grey,
        onSelected: picked.add,
      ),
    );
    await type(tester, 'ap');
    expect(paintedRemainder(tester), 'ple');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(hasPaintedRemainder(tester), isFalse);
    await submit(tester);
    expect(editableController(tester).text, 'ap');
    expect(picked, isEmpty);

    await tester.showKeyboard(field);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(paintedRemainder(tester), 'ricot');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await type(tester, 'app');
    expect(paintedRemainder(tester), 'le');
  });

  testWidgets('list reopens after onSelected clears the field', (tester) async {
    final calls = <String>[];
    await pump(
      tester,
      AutoCompletePlus<String>.fadeAndFloating(
        optionsBuilder: (value) {
          calls.add(value.text);
          return const [
            'apple',
            'apricot',
            'banana',
          ].where((o) => o.startsWith(value.text));
        },
        fadeTextStyle: grey,
        onSelected: (_) => editableController(tester).clear(),
      ),
    );
    final list = find.byType(AutoCompletePlusOptions<String>);
    await tester.tap(field);
    await tester.pumpAndSettle();
    await type(tester, 'ap');
    await tester.tap(find.descendant(of: list, matching: find.text('apple')));
    await tester.pumpAndSettle();
    expect(editableController(tester).text, isEmpty);
    expect(list, findsNothing);

    calls.clear();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(tester.widget<AutoCompletePlusOptions<String>>(list).options, [
      'apple',
      'apricot',
      'banana',
    ]);
    expect(calls, ['']);
  });

  testWidgets('mouse drag over the remainder selects only typed text', (
    tester,
  ) async {
    await pump(
      tester,
      AutoCompletePlus<String>.fade(
        optionsBuilder: startsWith,
        fadeTextStyle: grey,
      ),
    );
    await type(tester, 'ap');
    final render = tester.allRenderObjects.whereType<RenderEditable>().single;
    Offset at(int offset) => render.localToGlobal(
      render.getLocalRectForCaret(TextPosition(offset: offset)).center,
    );
    final gesture = await tester.startGesture(
      at(0),
      kind: PointerDeviceKind.mouse,
    );
    for (final offset in [2, 4, 5]) {
      await gesture.moveTo(at(offset));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();
    final selection = editableController(tester).selection;
    expect((selection.start, selection.end), (0, 2));
  });

  for (final (String name, Widget Function(Future<Iterable<String>>) build)
      in <(String, Widget Function(Future<Iterable<String>>))>[
        (
          'fadeAndFloating',
          (result) => AutoCompletePlus<String>.fadeAndFloating(
            optionsBuilder: (_) => result,
            fadeTextStyle: grey,
          ),
        ),
        (
          'floating',
          (result) =>
              AutoCompletePlus<String>.floating(optionsBuilder: (_) => result),
        ),
      ]) {
    testWidgets('$name: removing the field with a pending result is safe', (
      tester,
    ) async {
      final result = Completer<Iterable<String>>();
      await pump(tester, build(result.future));
      await type(tester, 'a');
      await tester.pumpWidget(const SizedBox());
      result.complete(['apple']);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
