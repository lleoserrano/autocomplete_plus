import 'dart:async';

import 'package:autocomplete_plus/autocomplete_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'editable_test_helpers.dart';

/// Options that finish loading after the user accepted a value, dismissed the
/// list or left the field.
void main() {
  const grey = TextStyle(color: Colors.grey);
  final field = find.byType(TextFormField);
  final list = find.byType(AutoCompletePlusOptions<String>);

  late Map<String, Completer<Iterable<String>>> pending;
  late List<String> calls;
  late List<String> picked;

  setUp(() {
    pending = {};
    calls = [];
    picked = [];
  });

  Future<Iterable<String>> load(TextEditingValue value) {
    calls.add(value.text);
    return (pending[value.text] = Completer<Iterable<String>>()).future;
  }

  Future<void> complete(
    WidgetTester tester,
    String text,
    List<String> options,
  ) async {
    pending[text]!.complete(options);
    await tester.pumpAndSettle();
  }

  Future<void> pump(
    WidgetTester tester, {
    TypeAutoComplete mode = TypeAutoComplete.both,
    void Function(String option)? onSelected,
  }) async {
    void select(String option) {
      picked.add(option);
      onSelected?.call(option);
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: switch (mode) {
            TypeAutoComplete.fade => AutoCompletePlus<String>.fade(
              optionsBuilder: load,
              fadeTextStyle: grey,
              onSelected: select,
            ),
            TypeAutoComplete.floating => AutoCompletePlus<String>.floating(
              optionsBuilder: load,
              onSelected: select,
            ),
            TypeAutoComplete.both => AutoCompletePlus<String>.fadeAndFloating(
              optionsBuilder: load,
              fadeTextStyle: grey,
              onSelected: select,
            ),
          },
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

  Future<void> blur(WidgetTester tester) async {
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
  }

  Future<void> refocus(WidgetTester tester) async {
    await tester.showKeyboard(field);
    await tester.pumpAndSettle();
  }

  /// Shows [options] for "a", then types "ap" and leaves it loading.
  Future<void> typeWhileLoading(
    WidgetTester tester, [
    List<String> options = const ['apple', 'apricot'],
  ]) async {
    await type(tester, 'a');
    await complete(tester, 'a', options);
    await type(tester, 'ap');
    expect(paintedRemainder(tester), 'ple');
  }

  for (final byTap in [false, true]) {
    testWidgets('fadeAndFloating: late options change nothing after '
        '${byTap ? 'a tap' : 'Enter'}', (tester) async {
      await pump(tester);
      await typeWhileLoading(tester, ['apple']);
      if (byTap) {
        await tester.tap(
          find.descendant(of: list, matching: find.text('apple')),
        );
        await tester.pumpAndSettle();
      } else {
        await submit(tester);
        await refocus(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
      expect(list, findsNothing);

      await complete(tester, 'ap', ['applesauce']);
      expect(editablePlainText(tester), 'apple');
      expect(list, findsNothing);

      await submit(tester);
      await refocus(tester);
      expect(editablePlainText(tester), 'apple');
      expect(find.text('applesauce'), findsNothing);
      expect(picked, ['apple']);

      await type(tester, 'app');
      await complete(tester, 'app', ['apple']);
      expect(paintedRemainder(tester), 'le');
    });
  }

  testWidgets('fade: accepting requests nothing and ignores late options', (
    tester,
  ) async {
    await pump(tester, mode: TypeAutoComplete.fade);
    await typeWhileLoading(tester);
    calls.clear();
    await submit(tester);
    await complete(tester, 'ap', ['applesauce']);
    await refocus(tester);
    expect(editablePlainText(tester), 'apple');
    await submit(tester);
    expect(picked, ['apple']);
    expect(calls, isEmpty);

    await type(tester, 'app');
    await complete(tester, 'app', ['apple']);
    expect(paintedRemainder(tester), 'le');
  });

  for (final wait in [true, false]) {
    testWidgets('Escape keeps late options hidden until an arrow key'
        '${wait ? '' : ', also within one frame'}', (tester) async {
      await pump(tester);
      await typeWhileLoading(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      if (wait) {
        await tester.pumpAndSettle();
      }
      await complete(tester, 'ap', ['apricot', 'apple']);
      expect(list, findsNothing);
      expect(hasPaintedRemainder(tester), isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      // The options that were held are the ones shown.
      expect(tester.widget<AutoCompletePlusOptions<String>>(list).options, [
        'apricot',
        'apple',
      ]);
      expect(paintedRemainder(tester), 'ple');
      await submit(tester);
      expect(picked, ['apple']);
    });
  }

  testWidgets('Escape before the first options keeps them hidden', (
    tester,
  ) async {
    await pump(tester);
    await type(tester, 'ap');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await complete(tester, 'ap', ['apple']);
    expect(list, findsNothing);
    expect(hasPaintedRemainder(tester), isFalse);
    await submit(tester);
    expect(picked, isEmpty);

    await refocus(tester);
    expect(list, findsOneWidget);
    expect(paintedRemainder(tester), 'ple');
  });

  testWidgets('typing after Escape shows only the new options', (tester) async {
    await pump(tester);
    await typeWhileLoading(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await type(tester, 'app');
    await complete(tester, 'ap', ['apricot']);
    expect(list, findsNothing);
    await complete(tester, 'app', ['apple']);
    expect(list, findsOneWidget);
    expect(paintedRemainder(tester), 'le');
  });

  testWidgets('Escape without a list still closes a dialog', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => Dialog(
                child: AutoCompletePlus<String>.fadeAndFloating(
                  optionsBuilder: load,
                  fadeTextStyle: grey,
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await type(tester, 'a');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    await complete(tester, 'a', ['apple']);
    expect(tester.takeException(), isNull);
  });

  for (final floating in [false, true]) {
    final name = floating ? 'fadeAndFloating' : 'fade';

    testWidgets('$name: nothing is drawn without focus', (tester) async {
      await pump(
        tester,
        mode: floating ? TypeAutoComplete.both : TypeAutoComplete.fade,
      );
      await typeWhileLoading(tester);
      await blur(tester);
      expect(editablePlainText(tester), 'ap');
      await complete(tester, 'ap', ['apricot']);
      expect(editablePlainText(tester), 'ap');
      expect(list, findsNothing);

      await refocus(tester);
      expect(paintedRemainder(tester), 'ricot');
      await submit(tester);
      expect(editableController(tester).text, 'apricot');
      expect(picked, ['apricot']);
    });

    testWidgets('$name: options come back after onSelected clears the field', (
      tester,
    ) async {
      await pump(
        tester,
        mode: floating ? TypeAutoComplete.both : TypeAutoComplete.fade,
        onSelected: (_) => editableController(tester).clear(),
      );
      await typeWhileLoading(tester);
      await submit(tester);
      await complete(tester, 'ap', ['applesauce']);
      expect(editablePlainText(tester), isEmpty);
      await refocus(tester);
      // The first call comes from the field getting focus.
      expect(calls, ['', 'a', 'ap', '']);
      if (floating) {
        await complete(tester, '', ['apple', 'banana']);
        expect(tester.widget<AutoCompletePlusOptions<String>>(list).options, [
          'apple',
          'banana',
        ]);
      }
      await type(tester, 'b');
      await complete(tester, 'b', ['banana']);
      expect(paintedRemainder(tester), 'anana');
    });
  }

  testWidgets('a custom field with its own focus node still draws', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AutoCompletePlus<String>.fade(
            optionsBuilder: load,
            fadeTextStyle: grey,
            fieldViewBuilder: (_, controller, _, onSubmitted, _, _, _) =>
                TextFormField(
                  controller: controller,
                  onFieldSubmitted: (_) => onSubmitted(),
                ),
          ),
        ),
      ),
    );
    await type(tester, 'a');
    await complete(tester, 'a', ['apple']);
    expect(paintedRemainder(tester), 'pple');
  });

  for (final mode in [TypeAutoComplete.floating, TypeAutoComplete.both]) {
    final inline = mode == TypeAutoComplete.both;

    testWidgets('${mode.name}: returning after Escape shows the late options', (
      tester,
    ) async {
      await pump(tester, mode: mode);
      await type(tester, 'a');
      await complete(tester, 'a', ['apple', 'avocado']);
      await type(tester, 'ap');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await complete(tester, 'ap', ['apricot', 'apple']);
      await blur(tester);
      expect(list, findsNothing);
      await refocus(tester);
      expect(tester.widget<AutoCompletePlusOptions<String>>(list).options, [
        'apricot',
        'apple',
      ]);
      expect(editablePlainText(tester), inline ? 'apricot' : 'ap');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(editablePlainText(tester), inline ? 'apple' : 'ap');
      await submit(tester);
      expect(editableController(tester).text, 'apple');
      expect(picked, ['apple']);
    });

    testWidgets(
      '${mode.name}: a tap selects the last option again when another one is '
      'highlighted',
      (tester) async {
        final apricot = find.descendant(
          of: list,
          matching: find.text('apricot'),
        );
        await pump(tester, mode: mode);
        await type(tester, 'a');
        await complete(tester, 'a', ['apple', 'apricot']);
        await tester.tap(apricot);
        await tester.pumpAndSettle();
        await type(tester, 'ap');
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(editablePlainText(tester), inline ? 'apple' : 'ap');
        await tester.tap(apricot);
        await tester.pumpAndSettle();
        expect(picked, ['apricot', 'apricot']);
        expect(editablePlainText(tester), 'apricot');
        expect(list, findsNothing);
      },
    );

    testWidgets(
      '${mode.name}: Enter right after empty options selects nothing',
      (tester) async {
        await pump(tester, mode: mode);
        await type(tester, 'ap');
        await complete(tester, 'ap', ['apple']);
        await submit(tester);
        await type(tester, 'app');
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        // Enter comes before the next frame, which removes the list.
        pending['app']!.complete([]);
        await tester.idle();
        await submit(tester);
        expect(picked, ['apple']);
        expect(editablePlainText(tester), 'app');
      },
    );

    testWidgets(
      '${mode.name}: submitting right after the field lost focus keeps a '
      'dialog open',
      (tester) async {
        late void Function() submitField;
        TextFormField buildField(
          BuildContext _,
          TextEditingController controller,
          FocusNode focusNode,
          void Function() onFieldSubmitted,
          InputDecoration? _,
          int? _,
          int? _,
        ) {
          submitField = onFieldSubmitted;
          return TextFormField(controller: controller, focusNode: focusNode);
        }

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => Dialog(
                    child: inline
                        ? AutoCompletePlus<String>.fadeAndFloating(
                            optionsBuilder: load,
                            fadeTextStyle: grey,
                            fieldViewBuilder: buildField,
                            onSelected: picked.add,
                          )
                        : AutoCompletePlus<String>.floating(
                            optionsBuilder: load,
                            fieldViewBuilder: buildField,
                            onSelected: picked.add,
                          ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await type(tester, 'ap');
        await complete(tester, 'ap', ['apple']);
        expect(list, findsOneWidget);
        // The submit comes before the next frame, which removes the list.
        FocusManager.instance.primaryFocus!.unfocus();
        await tester.idle();
        submitField();
        await tester.pumpAndSettle();
        expect(field, findsOneWidget);
        expect(editableController(tester).text, 'ap');
        expect(picked, isEmpty);
      },
    );

    for (final byTap in [false, true]) {
      final how = byTap ? 'a tap' : 'Enter';

      Future<void> accept(WidgetTester tester) async {
        if (byTap) {
          await tester.tap(
            find.descendant(of: list, matching: find.text('apple')),
          );
          await tester.pumpAndSettle();
        } else {
          await submit(tester);
        }
      }

      testWidgets('${mode.name}: $how selects the last option again when its '
          'full text was typed', (tester) async {
        await pump(
          tester,
          mode: mode,
          onSelected: (_) => editableController(tester).clear(),
        );
        await type(tester, 'ap');
        await complete(tester, 'ap', ['apple']);
        await accept(tester);
        expect(picked, ['apple']);
        // The options for "appl" are still loading when the text changes again.
        await type(tester, 'appl');
        await type(tester, 'apple');
        await complete(tester, 'apple', ['apple']);
        expect(list, findsOneWidget);
        await accept(tester);
        expect(picked, ['apple', 'apple']);
        expect(editableController(tester).text, isEmpty);
        expect(list, findsNothing);
      });

      testWidgets('${mode.name}: $how selects nothing again while the text did '
          'not change', (tester) async {
        await pump(tester, mode: mode);
        await type(tester, 'ap');
        await complete(tester, 'ap', ['apple']);
        await accept(tester);
        await blur(tester);
        await refocus(tester);
        expect(list, findsOneWidget);
        await accept(tester);
        expect(picked, ['apple']);
        expect(editablePlainText(tester), 'apple');
      });
    }

    for (final byTap in [false, true]) {
      for (final clears in [false, true]) {
        testWidgets('${mode.name}: the same option can be selected again by '
            '${byTap ? 'a tap' : 'Enter'} while options load'
            '${clears ? ', onSelected clears the field' : ''}', (tester) async {
          Future<void> accept() async {
            if (byTap) {
              await tester.tap(
                find.descendant(of: list, matching: find.text('apple')),
              );
              await tester.pumpAndSettle();
            } else {
              await submit(tester);
            }
          }

          await pump(
            tester,
            mode: mode,
            onSelected: (_) {
              if (clears) {
                editableController(tester).clear();
              }
            },
          );
          await type(tester, 'ap');
          await complete(tester, 'ap', ['apple', 'apricot']);
          await accept();
          expect(picked, ['apple']);
          final text = clears ? '' : 'apple';

          await type(tester, 'app');
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
          await tester.pumpAndSettle();
          expect(editablePlainText(tester), inline ? 'apple' : 'app');
          await accept();
          expect(picked, ['apple', 'apple']);
          expect(editablePlainText(tester), text);
          expect(list, findsNothing);

          await complete(tester, 'app', ['applesauce']);
          expect(editablePlainText(tester), text);
          expect(list, findsNothing);
          if (clears) {
            await complete(tester, '', ['banana']);
            expect(list, findsNothing);
          }
          await type(tester, 'b');
          await complete(tester, 'b', ['banana']);
          expect(tester.widget<AutoCompletePlusOptions<String>>(list).options, [
            'banana',
          ]);
        });
      }
    }
  }

  group('floating', () {
    Iterable<String> shown(WidgetTester tester) =>
        tester.widget<AutoCompletePlusOptions<String>>(list).options;

    Future<void> start(
      WidgetTester tester, {
      void Function(String option)? onSelected,
    }) async {
      await pump(
        tester,
        mode: TypeAutoComplete.floating,
        onSelected: onSelected,
      );
      await type(tester, 'a');
      await complete(tester, 'a', ['apple', 'apricot']);
      await type(tester, 'ap');
      expect(shown(tester), ['apple', 'apricot']);
    }

    Future<void> accept(WidgetTester tester, {required bool byTap}) async {
      if (byTap) {
        await tester.tap(
          find.descendant(of: list, matching: find.text('apple')),
        );
        await tester.pumpAndSettle();
      } else {
        await submit(tester);
      }
    }

    for (final byTap in [false, true]) {
      final how = byTap ? 'a tap' : 'Enter';

      testWidgets('late options change nothing after $how', (tester) async {
        await start(tester);
        await accept(tester, byTap: byTap);
        await complete(tester, 'ap', ['applesauce']);
        expect(list, findsNothing);
        await blur(tester);
        await refocus(tester);
        expect(find.text('applesauce'), findsNothing);
        await submit(tester);
        expect(editableController(tester).text, 'apple');
        expect(picked, ['apple']);
        expect(calls, ['', 'a', 'ap']);

        await type(tester, 'app');
        await complete(tester, 'app', ['applesauce']);
        expect(shown(tester), ['applesauce']);
      });

      testWidgets('list reopens after $how when onSelected clears the field', (
        tester,
      ) async {
        await start(
          tester,
          onSelected: (_) => editableController(tester).clear(),
        );
        await accept(tester, byTap: byTap);
        await complete(tester, 'ap', ['applesauce']);
        expect(list, findsNothing);
        await blur(tester);
        await refocus(tester);
        expect(list, findsOneWidget);
        expect(find.text('applesauce'), findsNothing);
        await type(tester, 'b');
        await complete(tester, 'b', ['banana']);
        expect(shown(tester), ['banana']);
      });
    }

    testWidgets('late options stay hidden after Escape', (tester) async {
      await start(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await complete(tester, 'ap', ['apricot', 'apple']);
      expect(list, findsNothing);
      await submit(tester);
      expect(editableController(tester).text, 'ap');
      expect(picked, isEmpty);
    });

    testWidgets('an arrow key after Escape shows the late options', (
      tester,
    ) async {
      await start(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await complete(tester, 'ap', ['apricot', 'apple']);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(shown(tester), ['apricot', 'apple']);
      await submit(tester);
      expect(picked, ['apple']);
    });

    testWidgets('typing after Escape shows the new options', (tester) async {
      await start(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await type(tester, 'app');
      await complete(tester, 'ap', ['apricot']);
      expect(list, findsNothing);
      await complete(tester, 'app', ['apple']);
      expect(shown(tester), ['apple']);
    });

    testWidgets('late empty options keep the typed text', (tester) async {
      await start(tester);
      await complete(tester, 'ap', []);
      expect(list, findsNothing);
      await submit(tester);
      expect(editableController(tester).text, 'ap');
      expect(picked, isEmpty);
    });
  });
}
