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

- Widget behaviour tests for `.fade`, `.floating`, and `.fadeAndFloating` before the ACP-2 fade redesign.
- Support for `OptionsViewOpenDirection.mostSpace` in the options panel alignment switch.
- `FadeInlineEditingController`: paints the autocomplete remainder inside the main field for `.fade` and `.fadeAndFloating`.

### Changed

- **Fade autocomplete:** one editable field; the suggestion suffix is drawn in `fadeTextStyle` instead of a second read-only field. Enter without a match keeps the typed text; Enter with an inline suggestion accepts it and calls `onSelected` once.
- `RawFadeAutoComplete` is constructed via a factory and takes `inlineFadeController` when using inline fade (external callers of `RawFadeAutoComplete` must pass the new parameter).

### Changed (ACP-1)

- Example Android Gradle plugin, Kotlin, Java 17, and Gradle wrapper aligned with Flutter 3.50.4 templates (APK build not verified on CI: no Android SDK on the dev server).
- `flutter_lints` raised to ^6.0.0.

## 0.0.1

* First release.
* Widget AutoCompletePlus
    * fade
    * floating
    * fadeAndFloating