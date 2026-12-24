import 'package:autocomplete_plus/autocomplete_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('public API expects material_ui widget types', () {
    final widget = AutoCompletePlus<String>.floating(
      optionsBuilder: (_) => const [],
      fieldDecoration: const InputDecoration(labelText: 'ok'),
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
              controller: controller,
              focusNode: focusNode,
              onFieldSubmitted: (_) => onFieldSubmitted(),
              decoration: decoration,
            );
          },
    );
    expect(widget, isA<AutoCompletePlus<String>>());
  });
}
