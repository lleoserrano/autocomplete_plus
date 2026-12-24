import 'package:autocomplete_plus/autocomplete_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _User {
  _User(this.label);

  final String label;
}

Future<void> _pumpField(
  WidgetTester tester,
  AutoCompletePlus<dynamic> widget, {
  Size viewport = const Size(800, 600),
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(24), child: widget),
      ),
    ),
  );
  await tester.pump();
}

List<TextFormField> _allFields(WidgetTester tester) =>
    tester.widgetList<TextFormField>(find.byType(TextFormField)).toList();

TextFormField _mainField(WidgetTester tester) => _allFields(tester).last;

TextFormField _fadeOverlayField(WidgetTester tester) =>
    _allFields(tester).first;

Future<void> _enterText(WidgetTester tester, String text) async {
  final field = find.byWidget(_mainField(tester));
  await tester.enterText(field, text);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _submitField(WidgetTester tester) async {
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

Rect _globalBounds(WidgetTester tester, Finder finder) {
  final RenderBox box = tester.renderObject<RenderBox>(finder);
  final Offset origin = box.localToGlobal(Offset.zero);
  return origin & box.size;
}

Finder _optionsPanel() =>
    find.byWidgetPredicate((widget) => widget is AutoCompletePlusOptions);

Finder _optionsListMaterial() =>
    find.descendant(of: _optionsPanel(), matching: find.byType(Material));

Finder _listOptionText(String label) =>
    find.descendant(of: _optionsPanel(), matching: find.text(label));

void _expectListGeometryMatchesField(
  WidgetTester tester, {
  required bool opensDown,
  TextDirection textDirection = TextDirection.ltr,
}) {
  final field = _globalBounds(tester, find.byWidget(_mainField(tester)));
  final list = _globalBounds(tester, _optionsListMaterial());
  expect(list.width, closeTo(field.width, 1));
  if (textDirection == TextDirection.ltr) {
    expect(list.left, closeTo(field.left, 1));
  } else {
    expect(list.right, closeTo(field.right, 1));
  }
  if (opensDown) {
    expect(list.top, closeTo(field.bottom, 8));
  } else {
    expect(list.bottom, closeTo(field.top, 8));
  }
}

Future<void> _pumpFloatingWithTextDirection(
  WidgetTester tester, {
  required TextDirection textDirection,
  required OptionsViewOpenDirection direction,
  required Iterable<String> Function(TextEditingValue) optionsBuilder,
}) async {
  final widget = AutoCompletePlus<String>.floating(
    optionsBuilder: optionsBuilder,
    optionsViewOpenDirection: direction,
    optionsMaxHeight: 120,
  );
  tester.view.physicalSize = const Size(400, 500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  final padded = Padding(padding: const EdgeInsets.all(24), child: widget);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Directionality(
          textDirection: textDirection,
          child: Column(children: [padded, const Spacer()]),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _pumpMostSpaceNearViewportEdge(
  WidgetTester tester, {
  required bool fieldNearBottom,
  required Iterable<String> Function(TextEditingValue) optionsBuilder,
}) async {
  final widget = AutoCompletePlus<String>.floating(
    optionsBuilder: optionsBuilder,
    optionsViewOpenDirection: OptionsViewOpenDirection.mostSpace,
    optionsMaxHeight: 120,
  );
  tester.view.physicalSize = const Size(400, 500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  final padded = Padding(padding: const EdgeInsets.all(24), child: widget);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: fieldNearBottom
            ? Column(children: [const Spacer(), padded])
            : Column(children: [padded, const Spacer()]),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _pumpFloatingNearViewportEdge(
  WidgetTester tester, {
  required bool fieldNearBottom,
  required OptionsViewOpenDirection direction,
  required Iterable<String> Function(TextEditingValue) optionsBuilder,
}) async {
  final widget = AutoCompletePlus<String>.floating(
    optionsBuilder: optionsBuilder,
    optionsViewOpenDirection: direction,
    optionsMaxHeight: 120,
  );
  tester.view.physicalSize = const Size(400, 500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  final padded = Padding(padding: const EdgeInsets.all(24), child: widget);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: fieldNearBottom
            ? Column(children: [const Spacer(), padded])
            : Column(children: [padded, const Spacer()]),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  const options = ['apple', 'apricot', 'banana'];

  Iterable<String> syncOptions(TextEditingValue value) {
    if (value.text.isEmpty) {
      return const [];
    }
    return options.where((o) => o.startsWith(value.text));
  }

  group('AutoCompletePlus.fade', () {
    testWidgets('typing shows fade suggestion from first match', (
      tester,
    ) async {
      await _pumpField(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fieldDecoration: const InputDecoration(labelText: 'fade'),
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      await _enterText(tester, 'ap');
      expect(_fadeOverlayField(tester).controller!.text, 'apple');
    });

    testWidgets('no match clears fade suggestion after a prior match', (
      tester,
    ) async {
      await _pumpField(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      await _enterText(tester, 'ap');
      expect(_fadeOverlayField(tester).controller!.text, 'apple');
      await _enterText(tester, 'zzz');
      expect(_fadeOverlayField(tester).controller!.text, isEmpty);
    });

    testWidgets('Enter with suggestion fills text and calls onSelected once', (
      tester,
    ) async {
      var selected = 0;
      String? value;
      await _pumpField(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
          onSelected: (v) {
            selected++;
            value = v;
          },
        ),
      );
      await _enterText(tester, 'app');
      await _submitField(tester);
      expect(_mainField(tester).controller!.text, 'apple');
      expect(selected, 1);
      expect(value, 'apple');
    });

    // ACP-2 defect: Enter with no suggestion must not clear typed text.
    testWidgets(
      'ACP-2 defect: Enter without suggestion clears typed text today',
      (tester) async {
        await _pumpField(
          tester,
          AutoCompletePlus<String>.fade(
            optionsBuilder: syncOptions,
            fadeTextStyle: const TextStyle(color: Colors.grey),
          ),
        );
        await _enterText(tester, 'zzz');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        expect(_mainField(tester).controller!.text, isEmpty);
      },
    );
  });

  group('AutoCompletePlus.floating', () {
    testWidgets('typing shows option in overlay list', (tester) async {
      await _pumpField(
        tester,
        AutoCompletePlus<String>.floating(
          optionsBuilder: syncOptions,
          fieldDecoration: const InputDecoration(labelText: 'float'),
        ),
      );
      await _enterText(tester, 'ban');
      expect(find.text('banana'), findsOneWidget);
    });

    testWidgets('no match hides overlay options', (tester) async {
      await _pumpField(
        tester,
        AutoCompletePlus<String>.floating(optionsBuilder: syncOptions),
      );
      await _enterText(tester, 'zzz');
      expect(find.text('apple'), findsNothing);
    });

    testWidgets('tap option selects and calls onSelected', (tester) async {
      String? picked;
      await _pumpField(
        tester,
        AutoCompletePlus<String>.floating(
          optionsBuilder: syncOptions,
          onSelected: (v) => picked = v,
        ),
      );
      await _enterText(tester, 'app');
      await tester.tap(find.text('apple'));
      await tester.pump();
      expect(picked, 'apple');
      expect(_mainField(tester).controller!.text, 'apple');
    });

    testWidgets('Enter with suggestion fills text and calls onSelected once', (
      tester,
    ) async {
      var selected = 0;
      await _pumpField(
        tester,
        AutoCompletePlus<String>.floating(
          optionsBuilder: syncOptions,
          onSelected: (_) => selected++,
        ),
      );
      await _enterText(tester, 'app');
      await _submitField(tester);
      expect(_mainField(tester).controller!.text, 'apple');
      expect(selected, 1);
    });

    testWidgets(
      'ACP-2 defect: Enter without suggestion clears typed text today',
      (tester) async {
        await _pumpField(
          tester,
          AutoCompletePlus<String>.floating(optionsBuilder: syncOptions),
        );
        await _enterText(tester, 'zzz');
        await _submitField(tester);
        expect(_mainField(tester).controller!.text, isEmpty);
      },
    );
  });

  group('AutoCompletePlus.fadeAndFloating', () {
    testWidgets('shows option row inside floating list', (tester) async {
      await _pumpField(
        tester,
        AutoCompletePlus<String>.fadeAndFloating(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      await _enterText(tester, 'app');
      expect(_listOptionText('apple'), findsOneWidget);
    });

    testWidgets('tap second list option updates text and onSelected once', (
      tester,
    ) async {
      String? picked;
      var count = 0;
      await _pumpField(
        tester,
        AutoCompletePlus<String>.fadeAndFloating(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
          onSelected: (v) {
            count++;
            picked = v;
          },
        ),
      );
      await _enterText(tester, 'a');
      await tester.tap(_listOptionText('apricot'));
      await tester.pump();
      expect(picked, 'apricot');
      expect(count, 1);
      expect(_mainField(tester).controller!.text, 'apricot');
    });

    testWidgets('Enter with suggestion fills text and calls onSelected once', (
      tester,
    ) async {
      var selected = 0;
      await _pumpField(
        tester,
        AutoCompletePlus<String>.fadeAndFloating(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
          onSelected: (_) => selected++,
        ),
      );
      await _enterText(tester, 'app');
      await _submitField(tester);
      expect(_mainField(tester).controller!.text, 'apple');
      expect(selected, 1);
    });

    testWidgets('no match clears list after a prior suggestion', (
      tester,
    ) async {
      await _pumpField(
        tester,
        AutoCompletePlus<String>.fadeAndFloating(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      await _enterText(tester, 'ap');
      expect(_listOptionText('apple'), findsOneWidget);
      await _enterText(tester, 'zzz');
      expect(_listOptionText('apple'), findsNothing);
    });

    testWidgets('tap list option calls onSelected with same object', (
      tester,
    ) async {
      final alan = _User('alan');
      final albert = _User('albert');
      _User? picked;
      await _pumpField(
        tester,
        AutoCompletePlus<_User>.fadeAndFloating(
          optionsBuilder: (value) => value.text.isEmpty
              ? const []
              : [
                  alan,
                  albert,
                ].where((u) => u.label.startsWith(value.text)).toList(),
          displayStringForOption: (u) => u.label,
          fadeTextStyle: const TextStyle(color: Colors.grey),
          onSelected: (u) => picked = u,
        ),
      );
      await _enterText(tester, 'al');
      await tester.tap(_listOptionText('albert'));
      await tester.pump();
      expect(identical(picked, albert), isTrue);
      expect(_mainField(tester).controller!.text, 'albert');
    });

    testWidgets('displayStringForOption with non-String T in list', (
      tester,
    ) async {
      final users = [_User('neo')];
      await _pumpField(
        tester,
        AutoCompletePlus<_User>.fadeAndFloating(
          optionsBuilder: (value) => value.text.isEmpty
              ? const []
              : users.where((u) => u.label.startsWith(value.text)),
          displayStringForOption: (u) => u.label,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      await _enterText(tester, 'n');
      expect(_listOptionText('neo'), findsOneWidget);
    });

    testWidgets('async optionsBuilder shows list options', (tester) async {
      await _pumpField(
        tester,
        AutoCompletePlus<String>.fadeAndFloating(
          optionsBuilder: (value) async {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            return syncOptions(value);
          },
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      await _enterText(tester, 'app');
      await tester.pump(const Duration(milliseconds: 30));
      expect(_listOptionText('apple'), findsOneWidget);
    });

    testWidgets('custom fieldViewBuilder is used', (tester) async {
      await _pumpField(
        tester,
        AutoCompletePlus<String>.fadeAndFloating(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
          fieldViewBuilder:
              (
                context,
                controller,
                focusNode,
                onFieldSubmitted,
                decoration,
                maxLines,
                minLines,
              ) {
                return TextFormField(
                  key: const Key('both-custom'),
                  controller: controller,
                  focusNode: focusNode,
                  onFieldSubmitted: (_) => onFieldSubmitted(),
                  decoration: decoration,
                );
              },
        ),
      );
      expect(find.byKey(const Key('both-custom')), findsOneWidget);
    });

    testWidgets(
      'ACP-2 defect: Enter without suggestion clears typed text today',
      (tester) async {
        await _pumpField(
          tester,
          AutoCompletePlus<String>.fadeAndFloating(
            optionsBuilder: syncOptions,
            fadeTextStyle: const TextStyle(color: Colors.grey),
          ),
        );
        await _enterText(tester, 'zzz');
        await _submitField(tester);
        expect(_mainField(tester).controller!.text, isEmpty);
      },
    );
  });

  group('displayStringForOption with non-String T', () {
    testWidgets('uses custom display string', (tester) async {
      final users = [_User('neo')];
      await _pumpField(
        tester,
        AutoCompletePlus<_User>.floating(
          optionsBuilder: (value) => value.text.isEmpty
              ? const []
              : users.where((u) => u.label.startsWith(value.text)),
          displayStringForOption: (u) => u.label,
        ),
      );
      await _enterText(tester, 'n');
      expect(find.text('neo'), findsOneWidget);
    });
  });

  group('custom fieldViewBuilder', () {
    testWidgets('receives controller and submits', (tester) async {
      var built = false;
      await _pumpField(
        tester,
        AutoCompletePlus<String>.floating(
          optionsBuilder: syncOptions,
          fieldViewBuilder:
              (
                context,
                controller,
                focusNode,
                onFieldSubmitted,
                decoration,
                maxLines,
                minLines,
              ) {
                built = true;
                return TextFormField(
                  key: const Key('custom'),
                  controller: controller,
                  focusNode: focusNode,
                  onFieldSubmitted: (_) => onFieldSubmitted(),
                  decoration: decoration,
                );
              },
        ),
      );
      expect(built, isTrue);
      expect(find.byKey(const Key('custom')), findsOneWidget);
    });
  });

  group('async optionsBuilder', () {
    testWidgets('shows options after Future completes', (tester) async {
      await _pumpField(
        tester,
        AutoCompletePlus<String>.floating(
          optionsBuilder: (value) async {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            return syncOptions(value);
          },
        ),
      );
      await _enterText(tester, 'app');
      await tester.pump(const Duration(milliseconds: 30));
      expect(find.text('apple'), findsOneWidget);
    });
  });

  group('options list alignment', () {
    testWidgets('opens down: list touches below field', (tester) async {
      await _pumpFloatingNearViewportEdge(
        tester,
        fieldNearBottom: false,
        direction: OptionsViewOpenDirection.down,
        optionsBuilder: syncOptions,
      );
      await _enterText(tester, 'a');
      _expectListGeometryMatchesField(tester, opensDown: true);
    });

    testWidgets('opens up: list touches above field', (tester) async {
      await _pumpFloatingNearViewportEdge(
        tester,
        fieldNearBottom: true,
        direction: OptionsViewOpenDirection.up,
        optionsBuilder: syncOptions,
      );
      await _enterText(tester, 'a');
      _expectListGeometryMatchesField(tester, opensDown: false);
    });

    testWidgets('RTL list width and right edge match field', (tester) async {
      await _pumpFloatingWithTextDirection(
        tester,
        textDirection: TextDirection.rtl,
        direction: OptionsViewOpenDirection.down,
        optionsBuilder: syncOptions,
      );
      await _enterText(tester, 'a');
      _expectListGeometryMatchesField(
        tester,
        opensDown: true,
        textDirection: TextDirection.rtl,
      );
    });

    testWidgets('fadeAndFloating list width matches field', (tester) async {
      await _pumpField(
        tester,
        AutoCompletePlus<String>.fadeAndFloating(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
          optionsMaxHeight: 120,
        ),
      );
      tester.view.physicalSize = const Size(400, 500);
      await _enterText(tester, 'a');
      final field = _globalBounds(tester, find.byWidget(_mainField(tester)));
      final list = _globalBounds(tester, _optionsListMaterial());
      expect(list.width, closeTo(field.width, 1));
      expect(list.left, closeTo(field.left, 1));
    });

    testWidgets('mostSpace near top opens down and list touches field', (
      tester,
    ) async {
      await _pumpMostSpaceNearViewportEdge(
        tester,
        fieldNearBottom: false,
        optionsBuilder: syncOptions,
      );
      await _enterText(tester, 'a');
      final field = _globalBounds(tester, find.byWidget(_mainField(tester)));
      final list = _globalBounds(tester, _optionsListMaterial());
      expect(list.top, closeTo(field.bottom, 8));
    });

    testWidgets('mostSpace near bottom opens up and list touches field', (
      tester,
    ) async {
      await _pumpMostSpaceNearViewportEdge(
        tester,
        fieldNearBottom: true,
        optionsBuilder: syncOptions,
      );
      await _enterText(tester, 'a');
      final field = _globalBounds(tester, find.byWidget(_mainField(tester)));
      final list = _globalBounds(tester, _optionsListMaterial());
      expect(list.bottom, closeTo(field.top, 8));
    });

    testWidgets(
      'mostSpace in nested overlay list touches field not root overlay',
      (tester) async {
        tester.view.physicalSize = const Size(400, 500);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  SizedBox(
                    height: 200,
                    child: Navigator(
                      initialRoute: '/',
                      onGenerateRoute: (settings) => MaterialPageRoute<void>(
                        builder: (context) => Column(
                          children: [
                            const Spacer(),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: AutoCompletePlus<String>.floating(
                                optionsBuilder: syncOptions,
                                optionsViewOpenDirection:
                                    OptionsViewOpenDirection.mostSpace,
                                optionsMaxHeight: 80,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(
                    height: 300,
                    child: ColoredBox(color: Color(0xFF111111)),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _enterText(tester, 'a');
        final field = _globalBounds(tester, find.byWidget(_mainField(tester)));
        final list = _globalBounds(tester, _optionsListMaterial());
        expect(list.bottom, closeTo(field.top, 8));
      },
    );
  });
}
