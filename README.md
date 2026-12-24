# autocomplete_plus

Flutter package **AutoCompletePlus** with fade overlay, floating list, or both.

Requires **Flutter >=3.50.4** and `package:material_ui/material_ui.dart` in apps that pass decorations or custom field builders.

```dart
import 'package:autocomplete_plus/autocomplete_plus.dart';
import 'package:material_ui/material_ui.dart';

AutoCompletePlus<String>.floating(
  optionsBuilder: (textEditingValue) =>
      textEditingValue.text.isEmpty
          ? []
          : _words.where(
              (element) => element.startsWith(textEditingValue.text),
            ),
  fieldDecoration: const InputDecoration(
    border: OutlineInputBorder(),
  ),
);
```

```dart
AutoCompletePlus<String>.fade(
  optionsBuilder: (textEditingValue) =>
      textEditingValue.text.isEmpty
          ? []
          : _words.where(
              (element) => element.startsWith(textEditingValue.text),
            ),
  fieldDecoration: const InputDecoration(
    border: OutlineInputBorder(),
  ),
  fadeTextStyle: const TextStyle(
    color: Colors.grey,
  ),
);
```

```dart
AutoCompletePlus<UserModel>.fadeAndFloating(
  optionsBuilder: (textEditingValue) =>
      textEditingValue.text.isEmpty
          ? []
          : _users.where(
              (element) => element.name.startsWith(textEditingValue.text),
            ),
  onSelected: (option) {
    // handle selection
  },
  fieldDecoration: const InputDecoration(
    border: OutlineInputBorder(),
  ),
  displayStringForOption: (option) => option.name,
  fadeTextStyle: const TextStyle(
    color: Colors.grey,
  ),
);
```