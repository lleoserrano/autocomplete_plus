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

Finder _optionsListMaterial() => find.descendant(
  of: find.byWidgetPredicate((widget) => widget is AutoCompletePlusOptions),
  matching: find.byType(Material),
);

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

    testWidgets('no match clears fade suggestion', (tester) async {
      await _pumpField(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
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
    testWidgets('shows fade and floating list together', (tester) async {
      await _pumpField(
        tester,
        AutoCompletePlus<String>.fadeAndFloating(
          optionsBuilder: syncOptions,
          fadeTextStyle: const TextStyle(color: Colors.grey),
        ),
      );
      await _enterText(tester, 'app');
      expect(find.text('apple'), findsWidgets);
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
    Finder optionsPanel() =>
        find.byWidgetPredicate((widget) => widget is AutoCompletePlusOptions);

    Alignment panelAlignment(WidgetTester tester) {
      final aligns = tester.widgetList<Align>(
        find.descendant(of: optionsPanel(), matching: find.byType(Align)),
      );
      return aligns.first.alignment as Alignment;
    }

    Future<void> pumpDirection(
      WidgetTester tester,
      OptionsViewOpenDirection direction,
    ) async {
      await _pumpField(
        tester,
        AutoCompletePlus<String>.floating(
          optionsBuilder: syncOptions,
          optionsViewOpenDirection: direction,
        ),
      );
      await _enterText(tester, 'a');
    }

    testWidgets('opens down: list grows from top of field', (tester) async {
      await pumpDirection(tester, OptionsViewOpenDirection.down);
      expect(panelAlignment(tester), Alignment.topLeft);
    });

    testWidgets('opens up: list grows from bottom of field', (tester) async {
      await pumpDirection(tester, OptionsViewOpenDirection.up);
      expect(panelAlignment(tester), Alignment.bottomLeft);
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
  });
}
