import 'package:autocomplete_plus/autocomplete_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'editable_test_helpers.dart';

typedef _Keys = List<LogicalKeyboardKey>;

const _ctrl = LogicalKeyboardKey.controlLeft;
const _alt = LogicalKeyboardKey.altLeft;
const _shift = LogicalKeyboardKey.shiftLeft;
const _meta = LogicalKeyboardKey.metaLeft;
const _end = LogicalKeyboardKey.end;
const _right = LogicalKeyboardKey.arrowRight;
const _delete = LogicalKeyboardKey.delete;

const _fadeStyle = TextStyle(color: Colors.grey);

/// Typed text and the only option that completes it.
const _texts = <String, String>{
  'ap': 'apple',
  "it's 3.": "it's 3.5 a-b",
  // The remainder moves the last word to the next line.
  'aaaa ap': 'aaaa applesauce',
  'aaaa\nb\ncccc ap': 'aaaa\nb\ncccc applesauce\nd',
};

const _multilineOnly = 'aaaa\nb\ncccc ap';

Iterable<String> _options(TextEditingValue value) => value.text.isEmpty
    ? const <String>[]
    : _texts.values.where((String o) => o.startsWith(value.text));

TextFormField _customField(
  BuildContext context,
  TextEditingController controller,
  FocusNode focusNode,
  VoidCallback onFieldSubmitted,
  InputDecoration? decoration,
  int? maxLines,
  int? minLines,
) => TextFormField(
  controller: controller,
  focusNode: focusNode,
  maxLines: maxLines,
  minLines: minLines,
);

Widget _fade(bool custom, int maxLines) => AutoCompletePlus<String>.fade(
  optionsBuilder: _options,
  fadeTextStyle: _fadeStyle,
  maxLines: maxLines,
  fieldViewBuilder: custom ? _customField : null,
);

Widget _fadeAndFloating(bool custom, int maxLines) =>
    AutoCompletePlus<String>.fadeAndFloating(
      optionsBuilder: _options,
      fadeTextStyle: _fadeStyle,
      maxLines: maxLines,
      fieldViewBuilder: custom ? _customField : null,
    );

Widget _ordinary(int maxLines) => TextFormField(maxLines: maxLines);

/// Every way to build a field with an inline suggestion.
final _setups = <(String, int, Widget Function())>[
  for (final int lines in <int>[1, 5])
    for (final bool custom in <bool>[false, true]) ...[
      (
        '.fade, $lines lines, custom field: $custom',
        lines,
        () => _fade(custom, lines),
      ),
      (
        '.fadeAndFloating, $lines lines, custom field: $custom',
        lines,
        () => _fadeAndFloating(custom, lines),
      ),
    ],
];

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 160, child: child),
        ),
      ),
    ),
  );
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextFormField), text);
  await tester.pump();
  await tester.pump();
}

Future<void> _press(WidgetTester tester, _Keys keys) async {
  for (final LogicalKeyboardKey key in keys) {
    await tester.sendKeyDownEvent(key);
  }
  for (final LogicalKeyboardKey key in keys.reversed) {
    await tester.sendKeyUpEvent(key);
  }
}

String _name(_Keys keys) => keys.map((k) => k.keyLabel).join('+');

(String, int, int) _state(WidgetTester tester) {
  final TextEditingValue value = editableController(tester).value;
  return (value.text, value.selection.baseOffset, value.selection.extentOffset);
}

/// Runs each action in [actions] on each text, first in an ordinary field and
/// then in half of the setups, which cover every pair of options. Expects the
/// same text and selection.
Future<void> _expectLikeOrdinaryField(
  WidgetTester tester,
  Map<String, Future<void> Function()> actions,
) async {
  Future<Map<String, (String, int, int)>> run(
    int lines, {
    required bool suggestion,
    String setup = '',
  }) async {
    final results = <String, (String, int, int)>{};
    for (final String text in _texts.keys) {
      if (lines == 1 && text == _multilineOnly) {
        continue;
      }
      for (final MapEntry(key: name, value: action) in actions.entries) {
        await _type(tester, text);
        expect(hasPaintedRemainder(tester), suggestion);
        await action();
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$setup "$text" $name');
        results['"$text" $name'] = _state(tester);
      }
    }
    return results;
  }

  final expected = <int, Map<String, (String, int, int)>>{};
  for (final int lines in <int>[1, 5]) {
    await _pump(tester, _ordinary(lines));
    expected[lines] = await run(lines, suggestion: false);
  }
  for (final int i in <int>[0, 3, 5, 6]) {
    final (String setup, int lines, Widget Function() build) = _setups[i];
    await _pump(tester, build());
    expect(
      await run(lines, suggestion: true, setup: setup),
      expected[lines],
      reason: setup,
    );
  }
}

const _pcPlatforms = <TargetPlatform>{
  TargetPlatform.android,
  TargetPlatform.linux,
  TargetPlatform.windows,
};
const _applePlatforms = <TargetPlatform>{
  TargetPlatform.macOS,
  TargetPlatform.iOS,
};

void main() {
  group('keys that move or delete to the right do nothing at the end', () {
    void check(Set<TargetPlatform> platforms, List<_Keys> shortcuts) {
      for (final _Keys keys in shortcuts) {
        testWidgets(_name(keys), (tester) async {
          for (final (String setup, _, Widget Function() build) in _setups) {
            await _pump(tester, build());
            await _type(tester, 'ap');
            expect(paintedRemainder(tester), 'ple', reason: setup);
            await _press(tester, keys);
            await tester.pump();
            expect(tester.takeException(), isNull, reason: setup);
            expect(_state(tester), ('ap', 2, 2), reason: setup);
            expect(paintedRemainder(tester), 'ple', reason: setup);
          }
        }, variant: TargetPlatformVariant(platforms));
      }
    }

    check(_pcPlatforms, <_Keys>[
      [_end],
      [_shift, _end],
      [_ctrl, _right],
      [_ctrl, _delete],
      [_alt, _delete],
    ]);
    check(_applePlatforms, <_Keys>[
      [_meta, _right],
      [_meta, _shift, _right],
      [_alt, _right],
      [_ctrl, LogicalKeyboardKey.keyE],
      [_meta, _delete],
      [_alt, _delete],
    ]);
  });

  testWidgets('every editing key acts like in an ordinary field', (
    tester,
  ) async {
    final bool apple = _applePlatforms.contains(defaultTargetPlatform);
    final shortcuts = <_Keys>[
      for (final _Keys modifiers in <_Keys>[
        [],
        [_shift],
        [_ctrl],
        [_alt],
        [_shift, _ctrl],
        [_shift, _alt],
        if (apple) ...[
          [_meta],
          [_shift, _meta],
        ],
      ]) ...[
        for (final key in <LogicalKeyboardKey>[
          LogicalKeyboardKey.home,
          _end,
          LogicalKeyboardKey.arrowLeft,
          _right,
          LogicalKeyboardKey.backspace,
          _delete,
        ])
          [...modifiers, key],
        // The list uses the other shortcuts with these keys.
        if (modifiers.contains(_shift) || modifiers.contains(_alt))
          for (final key in <LogicalKeyboardKey>[
            LogicalKeyboardKey.arrowUp,
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.pageUp,
            LogicalKeyboardKey.pageDown,
          ])
            [...modifiers, key],
      ],
      if (apple)
        for (final key in <LogicalKeyboardKey>[
          LogicalKeyboardKey.keyA,
          LogicalKeyboardKey.keyB,
          LogicalKeyboardKey.keyE,
          LogicalKeyboardKey.keyF,
          LogicalKeyboardKey.keyK,
          LogicalKeyboardKey.keyN,
          LogicalKeyboardKey.keyP,
          LogicalKeyboardKey.keyT,
        ])
          [_ctrl, key],
      [if (apple) _meta else _ctrl, LogicalKeyboardKey.keyA],
    ];
    await _expectLikeOrdinaryField(tester, {
      for (final _Keys keys in shortcuts)
        _name(keys): () => _press(tester, keys),
    });
  }, variant: TargetPlatformVariant.all(excluding: {TargetPlatform.fuchsia}));

  testWidgets('keys pressed one after another act like in an ordinary field', (
    tester,
  ) async {
    const up = <LogicalKeyboardKey>[_shift, LogicalKeyboardKey.arrowUp];
    const left = <LogicalKeyboardKey>[LogicalKeyboardKey.arrowLeft];
    await _expectLikeOrdinaryField(tester, {
      // The second line is shorter: the column must come from the first press.
      'Up twice': () async {
        await _press(tester, up);
        await tester.pump();
        await _press(tester, up);
      },
      // The suggestion is still drawn when the second key arrives.
      'Left and End in one frame': () async {
        await _press(tester, left);
        await _press(tester, [_end]);
      },
      'Left and delete word in one frame': () async {
        await _press(tester, left);
        await _press(tester, [_ctrl, _delete]);
      },
      'Backspace and Up in one frame': () async {
        await _press(tester, [LogicalKeyboardKey.backspace]);
        await _press(tester, up);
      },
      'Delete word and Down in one frame': () async {
        await _press(tester, [_alt, LogicalKeyboardKey.backspace]);
        await _press(tester, [_shift, LogicalKeyboardKey.arrowDown]);
      },
    });
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('two keys in one frame act like in an ordinary field with '
      'and without a suggestion', (tester) async {
    const backspace = LogicalKeyboardKey.backspace;
    const pairs = <(String, _Keys, _Keys)>[
      ('ap', [_alt, backspace], [_shift, LogicalKeyboardKey.arrowDown]),
      ('ab\ncd\nef', [backspace], [_shift, LogicalKeyboardKey.arrowUp]),
    ];
    Future<List<(String, int, int)>> run({required bool suggestion}) async {
      final results = <(String, int, int)>[];
      for (final (String text, _Keys first, _Keys second) in pairs) {
        await _type(tester, text);
        expect(hasPaintedRemainder(tester), suggestion);
        await _press(tester, first);
        await _press(tester, second);
        expect(tester.takeException(), isNull, reason: text);
        results.add(_state(tester));
        await tester.pump();
      }
      return results;
    }

    await _pump(tester, _ordinary(5));
    final List<(String, int, int)> expected = await run(suggestion: false);
    for (final suggestion in <bool>[false, true]) {
      await _pump(
        tester,
        AutoCompletePlus<String>.fade(
          optionsBuilder: (value) => <String>[
            if (suggestion && value.text.isNotEmpty)
              for (final (String text, _, _) in pairs)
                if (text.startsWith(value.text)) '${text}ple',
          ],
          fadeTextStyle: _fadeStyle,
          maxLines: 5,
        ),
      );
      expect(
        await run(suggestion: suggestion),
        expected,
        reason: 'suggestion: $suggestion',
      );
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('the caret stays visible in long right-to-left text', (
    tester,
  ) async {
    const text = 'the quick brown fox jumps over the la';
    await _pump(
      tester,
      Directionality(
        textDirection: TextDirection.rtl,
        child: AutoCompletePlus<String>.fade(
          optionsBuilder: (_) => const <String>['${text}zy dog and runs away'],
          fadeTextStyle: _fadeStyle,
        ),
      ),
    );
    final RenderEditable field = tester.allRenderObjects
        .whereType<RenderEditable>()
        .single;
    void expectVisibleCaret(String reason) {
      final Rect caret = field.getLocalRectForCaret(
        const TextPosition(offset: text.length),
      );
      expect(
        caret.center.dx,
        inInclusiveRange(0, field.size.width),
        reason: reason,
      );
    }

    await _type(tester, text);
    await tester.pumpAndSettle();
    expect(hasPaintedRemainder(tester), isTrue);
    expectVisibleCaret('before the keys');
    for (final _Keys keys in <_Keys>[
      [_end],
      [_ctrl, _right],
      [_shift, LogicalKeyboardKey.arrowDown],
      [_shift, LogicalKeyboardKey.pageDown],
    ]) {
      await _press(tester, keys);
      await tester.pumpAndSettle();
      expect(_state(tester), (text, text.length, text.length));
      expectVisibleCaret(_name(keys));
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('macOS text commands act like in an ordinary field', (
    tester,
  ) async {
    Future<void> send(String selector) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.textInput.name,
          SystemChannels.textInput.codec.encodeMethodCall(
            MethodCall('TextInputClient.performSelectors', <dynamic>[
              -1,
              <String>[selector],
            ]),
          ),
          (_) {},
        );
    await _expectLikeOrdinaryField(tester, {
      for (final selector in <String>[
        'deleteWordBackward:',
        'deleteToBeginningOfLine:',
        'deleteWordForward:',
        'deleteToEndOfLine:',
        'moveUp:',
        'moveDown:',
        'moveWordLeft:',
        'moveWordRight:',
        'moveToEndOfParagraph:',
        'moveWordRightAndModifySelection:',
        'moveParagraphForwardAndModifySelection:',
        'moveToRightEndOfLineAndModifySelection:',
        'moveToEndOfDocumentAndModifySelection:',
      ])
        selector: () => send(selector),
    });
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('the suggestion is drawn again after a key that does nothing', (
    tester,
  ) async {
    await _pump(tester, _fade(false, 5));
    await _type(tester, 'aaaa ap');
    final RenderEditable field = tester.allRenderObjects
        .whereType<RenderEditable>()
        .single;
    final double height = field.size.height;
    await _press(tester, [_end]);
    await tester.pump();
    expect(paintedRemainder(tester), 'plesauce');
    expect(field.size.height, height);
  });

  testWidgets('an app can still replace an editing action', (tester) async {
    var calls = 0;
    var callDefault = false;
    await _pump(
      tester,
      Actions(
        actions: <Type, Action<Intent>>{
          DeleteToNextWordBoundaryIntent: _AppAction(() {
            calls++;
            return callDefault;
          }),
        },
        child: _fade(false, 1),
      ),
    );
    await _type(tester, 'ap');
    await _press(tester, [_ctrl, LogicalKeyboardKey.backspace]);
    await tester.pump();
    expect(calls, 1);
    expect(_state(tester), ('ap', 2, 2));

    callDefault = true;
    await _press(tester, [_ctrl, _delete]);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(calls, 2);
    expect(_state(tester), ('ap', 2, 2));

    await _press(tester, [_ctrl, LogicalKeyboardKey.backspace]);
    await tester.pump();
    expect(calls, 3);
    expect(_state(tester), ('', 0, 0));
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}

class _AppAction extends Action<DeleteToNextWordBoundaryIntent> {
  _AppAction(this._callDefault);

  final bool Function() _callDefault;

  @override
  Object? invoke(DeleteToNextWordBoundaryIntent intent) =>
      _callDefault() ? callingAction?.invoke(intent) : null;
}
