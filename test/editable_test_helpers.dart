import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Finder get _renderEditableFinder => find.byElementPredicate(
  (Element element) => element.renderObject is RenderEditable,
);

TextEditingController editableController(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).controller;

String editablePlainText(WidgetTester tester) {
  final render = tester.renderObject<RenderEditable>(_renderEditableFinder);
  return render.text!.toPlainText(includeSemanticsLabels: false);
}

bool hasPaintedRemainder(WidgetTester tester) {
  final controller = editableController(tester);
  final plain = editablePlainText(tester);
  final typed = controller.text;
  return plain.length > typed.length &&
      plain.startsWith(typed) &&
      plain.substring(typed.length).isNotEmpty;
}

String paintedRemainder(WidgetTester tester) {
  final typed = editableController(tester).text;
  final plain = editablePlainText(tester);
  if (!plain.startsWith(typed) || plain.length <= typed.length) {
    return '';
  }
  return plain.substring(typed.length);
}

TextStyle? paintedRemainderStyle(WidgetTester tester) {
  final render = tester.renderObject<RenderEditable>(_renderEditableFinder);
  final span = render.text;
  if (span == null) {
    return null;
  }
  final String remainder = paintedRemainder(tester);
  if (remainder.isEmpty) {
    return null;
  }
  TextStyle? fadeStyle;
  void walk(InlineSpan node) {
    if (node is TextSpan) {
      if (node.text == remainder) {
        fadeStyle = node.style;
        return;
      }
      node.children?.forEach(walk);
    }
  }

  walk(span);
  return fadeStyle;
}
