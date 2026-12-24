## Unreleased

### Breaking changes (migration)

- Minimum SDKs: **Dart ^3.14.0**, **Flutter >=3.50.4**.
- The package imports `package:material_ui/material_ui.dart`. Public parameters such as
  `fieldDecoration`, `fieldViewBuilder`, and `optionsViewBuilder` use `material_ui` types
  (`InputDecoration`, `TextFormField`, etc.). Apps that still pass types from
  `package:flutter/material.dart` get an analyzer error (`argument_type_not_assignable`);
  migrate call sites to import `material_ui` (or re-export types through your own UI layer).
- Added a direct dependency on `material_ui: ^1.14.0`.

### Added

- Widget behaviour tests for `.fade`, `.floating`, and `.fadeAndFloating`.
- Support for `OptionsViewOpenDirection.mostSpace` in the options panel alignment switch.
- `AutoCompletePlusOptions.onOptionHighlighted`: optional callback with the highlighted option.
- Inline fade: the autocomplete remainder is painted inside the main field for `.fade` and `.fadeAndFloating`.

### Changed

- **Fade autocomplete:** one editable field; the suggestion suffix is drawn in `fadeTextStyle` instead of a second read-only field. Enter without a match keeps the typed text; Enter with an inline suggestion accepts it and calls `onSelected` once.
- In `.fade`, Enter calls `onSelected` only when a suggestion is drawn. Before, it selected the first option even when nothing was shown.
- In `.fadeAndFloating`, closing the list (for example with Escape) also hides the inline suggestion.
- In `.floating` and `.fadeAndFloating`, options that finish loading after Escape stay hidden until the user types, reopens the list or returns to the field. Flutter's own `Autocomplete` opens the list again.
- Options that are still loading when a value is accepted are ignored, in all three constructors. Flutter's own `Autocomplete` shows them. Accepting a value does not request new options.
- The option that was selected last can be selected again as soon as the text changes, also while new options are loading. Flutter's own `Autocomplete` ignores it until they arrive.
- The inline suggestion is only drawn while the field has focus.
- `optionsBuilder` no longer runs again when only the caret or the highlighted option changes.
- `RawFadeAutoComplete` used directly with `TypeAutoComplete.fade` or `.both`: the suggestion is no longer drawn from `fadeController` (it still receives the suggested text). Only the controller that `AutoCompletePlus` creates draws the inline suggestion, so use `AutoCompletePlus.fade` or `.fadeAndFloating` to show it.

### Changed (maintenance)

- Example Android Gradle plugin, Kotlin, Java 17, and Gradle wrapper aligned with Flutter 3.50.4 templates (APK build not verified on CI: no Android SDK on the dev server).
- `flutter_lints` raised to ^6.0.0.

## 0.0.1

* First release.
* Widget AutoCompletePlus
    * fade
    * floating
    * fadeAndFloating