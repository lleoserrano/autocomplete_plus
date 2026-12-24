import 'package:autocomplete_plus/autocomplete_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'editable_test_helpers.dart';

class _Fruit {
  _Fruit(this.name);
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

void main() {
  const options = <String>['apple', 'apricot', 'banana'];

  Iterable<String> syncOptions(TextEditingValue value) {
    if (value.text.isEmpty) {
      return const [];
    }
    return options.where((o) => o.startsWith(value.text));
  }

  testWidgets('options generation survives parent rebuild (point 1)', (
    tester,
  ) async {
    var rebuilds = 0;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          return Column(
            children: [
              AutoCompletePlus<String>.fade(
                key: ValueKey<int>(rebuilds),
                optionsBuilder: syncOptions,
                fadeTextStyle: const TextStyle(color: Colors.grey),
              ),
              TextButton(
                onPressed: () => setState(() => rebuilds++),
                child: const Text('rebuild'),
              ),
            ],
          );
        },
      ),
    );
  final field = find.byType(TextFormField);
    await tester.enterText(field, 'ap');
    await tester.pump();
    expect(paintedRemainder(tester), 'ple');
    await tester.tap(find.text('rebuild'));
    await tester.pump();
    await tester.enterText(field, 'apr');
    await tester.pump();
    expect(paintedRemainder(tester), 'icot');
  });

  testWidgets('fadeAndFloating clears remainder when options empty (point 2)',
      (tester) async {
    await _pump(
      tester,
      AutoCompletePlus<String>.fadeAndFloating(
        optionsBuilder: (v) => v.text == 'ap'
            ? const <String>['apricot']
            : const <String>[],
        fadeTextStyle: const TextStyle(color: Colors.grey),
      ),
    );
    final field = find.byType(TextFormField);
    await tester.enterText(field, 'ap');
    await tester.pump();
    expect(hasPaintedRemainder(tester), isTrue);
    await tester.enterText(field, 'zzz');
    await tester.pump();
    expect(hasPaintedRemainder(tester), isFalse);
  });

  testWidgets('fadeTextStyle updates on rebuild (point 3)', (tester) async {
    var redFade = false;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          return Column(
            children: [
              AutoCompletePlus<String>.fade(
                optionsBuilder: syncOptions,
                fadeTextStyle: TextStyle(
                  color: redFade ? Colors.red : Colors.grey,
                ),
              ),
              TextButton(
                onPressed: () => setState(() => redFade = true),
                child: const Text('red'),
              ),
            ],
          );
        },
      ),
    );
    await tester.enterText(find.byType(TextFormField), 'ap');
    await tester.pump();
    expect(paintedRemainderStyle(tester)?.color, Colors.grey);
    await tester.tap(find.text('red'));
    await tester.pump();
    expect(paintedRemainderStyle(tester)?.color, Colors.red);
  });

  testWidgets('outer semantics expose label hint error not suggestion (point 4)',
      (tester) async {
    await _pump(
      tester,
      AutoCompletePlus<String>.fade(
        optionsBuilder: syncOptions,
        fadeTextStyle: const TextStyle(color: Colors.grey),
        fieldDecoration: const InputDecoration(
          labelText: 'Fruit',
          hintText: 'Type here',
          errorText: 'Required',
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField), 'ap');
    await tester.pump();
    final semantics = tester.getSemantics(
      find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.value == 'ap',
      ),
    );
    expect(semantics.label, 'Fruit');
    expect(semantics.hint, 'Required');
    expect(semantics.value, 'ap');

    await _pump(
      tester,
      TextFormField(
        decoration: const InputDecoration(
          labelText: 'Fruit',
          hintText: 'Type here',
          errorText: 'Required',
        ),
      ),
    );
    final plain = tester.getSemantics(find.byType(TextFormField));
    expect(plain.label, contains('Fruit'));
    expect(plain.value, isEmpty);
  });

  testWidgets('optionsViewBuilder works for non-String T (point 5)', (
    tester,
  ) async {
    var builderRan = false;
    await _pump(
      tester,
      SizedBox(
        height: 400,
        child: AutoCompletePlus<_Fruit>.floating(
          optionsBuilder: (v) => v.text.isEmpty
              ? const <_Fruit>[]
              : [_Fruit('apricot')],
          displayStringForOption: (f) => f.name,
          optionsViewBuilder: (context, fruit) {
            builderRan = true;
            return Text('custom:${fruit.name}');
          },
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField), 'a');
    await tester.pump();
    expect(builderRan, isTrue);
    expect(find.text('custom:apricot'), findsOneWidget);
  });

  testWidgets('narrower prefix repaints remainder from new first match (point 8)', (
    tester,
  ) async {
    await _pump(
      tester,
      AutoCompletePlus<String>.fade(
        optionsBuilder: syncOptions,
        fadeTextStyle: const TextStyle(color: Colors.grey),
      ),
    );
    await tester.enterText(find.byType(TextFormField), 'a');
    await tester.pump();
    expect(paintedRemainder(tester), 'pple');
    await tester.enterText(find.byType(TextFormField), 'apr');
    await tester.pump();
    expect(paintedRemainder(tester), 'icot');
    expect(paintedRemainderStyle(tester)?.color, Colors.grey);
  });

  testWidgets('RTL painted remainder suffix (point 8)', (tester) async {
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
    expect(editablePlainText(tester), 'apple');
    expect(paintedRemainder(tester), 'ple');
  });

  testWidgets('caret past typed text hides painted remainder (point 8)', (
    tester,
  ) async {
    await _pump(
      tester,
      AutoCompletePlus<String>.fade(
        optionsBuilder: syncOptions,
        fadeTextStyle: const TextStyle(color: Colors.grey),
      ),
    );
    final controller = editableController(tester);
    await tester.enterText(find.byType(TextFormField), 'ap');
    await tester.pump();
    expect(hasPaintedRemainder(tester), isTrue);
    controller.value = controller.value.copyWith(
      selection: const TextSelection.collapsed(offset: 1),
    );
    await tester.pump();
    expect(hasPaintedRemainder(tester), isFalse);
  });

  testWidgets('select-all uses typed length only (point 8)', (tester) async {
    await _pump(
      tester,
      AutoCompletePlus<String>.fade(
        optionsBuilder: syncOptions,
        fadeTextStyle: const TextStyle(color: Colors.grey),
      ),
    );
    final controller = editableController(tester);
    await tester.enterText(find.byType(TextFormField), 'ap');
    await tester.pump();
    controller.value = controller.value.copyWith(
      selection: TextSelection(baseOffset: 0, extentOffset: controller.text.length),
    );
    expect(controller.selection.end, 2);
    expect(editablePlainText(tester).length, greaterThan(2));
  });

  testWidgets('keyboard highlight changes the painted remainder', (
    tester,
  ) async {
    await _pump(
      tester,
      AutoCompletePlus<String>.fadeAndFloating(
        optionsBuilder: syncOptions,
        fadeTextStyle: const TextStyle(color: Colors.grey),
      ),
    );
    await tester.enterText(find.byType(TextFormField), 'a');
    await tester.pumpAndSettle();
    expect(paintedRemainder(tester), 'pple');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(paintedRemainder(tester), 'pricot');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(paintedRemainder(tester), 'pple');
  });

  testWidgets('remainder matches the option Enter selects after more typing', (
    tester,
  ) async {
    final picked = <String>[];
    await _pump(
      tester,
      AutoCompletePlus<String>.fadeAndFloating(
        optionsBuilder: syncOptions,
        fadeTextStyle: const TextStyle(color: Colors.grey),
        onSelected: picked.add,
      ),
    );
    final field = find.byType(TextFormField);
    await tester.enterText(field, 'a');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.enterText(field, 'ap');
    await tester.pumpAndSettle();
    expect(paintedRemainder(tester), 'ricot');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(picked, ['apricot']);
  });

  testWidgets('suggestion returns when the text before a selection is retyped', (
    tester,
  ) async {
    await _pump(
      tester,
      AutoCompletePlus<String>.fadeAndFloating(
        optionsBuilder: syncOptions,
        fadeTextStyle: const TextStyle(color: Colors.grey),
      ),
    );
    final field = find.byType(TextFormField);
    await tester.enterText(field, 'ap');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(editableController(tester).text, 'apple');
    await tester.showKeyboard(field);
    await tester.enterText(field, 'ap');
    await tester.pumpAndSettle();
    expect(paintedRemainder(tester), 'ple');
  });
}
