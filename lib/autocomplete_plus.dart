import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

enum TypeAutoComplete { fade, floating, both }

/// Controller that paints the untyped suggestion suffix inside [EditableText].
class FadeInlineEditingController<T extends Object>
    extends TextEditingController {
  FadeInlineEditingController({
    required this.fadeTextStyle,
    required this.displayStringForOption,
  });

  final TextStyle fadeTextStyle;
  final String Function(T) displayStringForOption;

  T? _suggestionOption;
  int _latestOptionsGeneration = 0;

  T? get suggestionOption => _suggestionOption;

  String? get suggestionText => _suggestionOption == null
      ? null
      : displayStringForOption(_suggestionOption as T);

  void applyOptions(Iterable<T> options, {required int generation}) {
    if (generation < _latestOptionsGeneration) {
      return;
    }
    _latestOptionsGeneration = generation;
    final T? next = options.isEmpty ? null : options.first;
    if (!identical(_suggestionOption, next) && (_suggestionOption != next)) {
      _suggestionOption = next;
      notifyListeners();
    }
  }

  void applyHighlightedOption(T option) {
    if (!identical(_suggestionOption, option)) {
      _suggestionOption = option;
      notifyListeners();
    }
  }

  void clearSuggestion() {
    if (_suggestionOption != null) {
      _suggestionOption = null;
      notifyListeners();
    }
  }

  bool get hasVisibleRemainder {
    final String? suggestion = suggestionText;
    if (suggestion == null) {
      return false;
    }
    final String typed = text;
    if (typed.isEmpty) {
      return false;
    }
    if (!selection.isCollapsed || selection.end != typed.length) {
      return false;
    }
    return suggestion.length > typed.length &&
        suggestion.toLowerCase().startsWith(typed.toLowerCase());
  }

  bool completeVisibleSuggestion() {
    final String? suggestion = suggestionText;
    if (!hasVisibleRemainder || suggestion == null) {
      return false;
    }
    value = TextEditingValue(
      text: suggestion,
      selection: TextSelection.collapsed(offset: suggestion.length),
    );
    return true;
  }

  @override
  set value(TextEditingValue newValue) {
    super.value = _clampToTypedPortion(newValue);
  }

  TextEditingValue _clampToTypedPortion(TextEditingValue input) {
    final String typed = input.text;
    int cap(int offset) => offset.clamp(0, typed.length);
    final TextRange composing = input.composing;
    return TextEditingValue(
      text: typed,
      selection: TextSelection(
        baseOffset: cap(input.selection.baseOffset),
        extentOffset: cap(input.selection.extentOffset),
      ),
      composing: composing.isValid && composing.end <= typed.length
          ? composing
          : TextRange.empty,
    );
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (!hasVisibleRemainder) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }

    final String suggestion = suggestionText!;
    final String remainder = suggestion.substring(text.length);
    final TextSpan remainderSpan = TextSpan(
      text: remainder,
      style: fadeTextStyle,
    );

    if (!withComposing || !value.isComposingRangeValid) {
      return TextSpan(
        style: style,
        children: [
          TextSpan(text: text),
          remainderSpan,
        ],
      );
    }

    final TextStyle composingStyle =
        style?.merge(const TextStyle(decoration: TextDecoration.underline)) ??
        const TextStyle(decoration: TextDecoration.underline);

    return TextSpan(
      style: style,
      children: [
        TextSpan(text: value.composing.textBefore(value.text)),
        TextSpan(
          style: composingStyle,
          text: value.composing.textInside(value.text),
        ),
        TextSpan(text: value.composing.textAfter(value.text)),
        remainderSpan,
      ],
    );
  }
}

class AutoCompletePlus<T extends Object> extends StatefulWidget {
  final FutureOr<Iterable<T>> Function(TextEditingValue textEditingValue)
  optionsBuilder;
  final InputDecoration? fieldDecoration;
  final BoxDecoration? optionsBoxDecorations;
  final TextFormField Function(
    BuildContext context,
    TextEditingController controller,
    FocusNode focusNode,
    void Function() onFieldSubmitted,
    InputDecoration? decoration,
    int? maxLines,
    int? minLines,
  )?
  fieldViewBuilder;
  final TextStyle fadeTextStyle;
  final Widget Function(BuildContext context, T option)? optionsViewBuilder;
  final TypeAutoComplete typeAutoComplete;
  final String Function(T) displayStringForOption;
  final void Function(T option)? onSelected;
  final double optionsMaxHeight;
  final OptionsViewOpenDirection optionsViewOpenDirection;
  final int? maxLines;
  final int? minLines;

  const AutoCompletePlus.fade({
    super.key,
    required this.optionsBuilder,
    this.fieldDecoration,
    this.fieldViewBuilder,
    required this.fadeTextStyle,
    this.onSelected,
    this.optionsMaxHeight = 200,
    this.maxLines = 1,
    this.minLines,
  }) : typeAutoComplete = TypeAutoComplete.fade,
       optionsViewBuilder = null,
       optionsBoxDecorations = null,
       optionsViewOpenDirection = OptionsViewOpenDirection.down,
       displayStringForOption = AutoCompletePlus.defaultStringForOption;

  const AutoCompletePlus.floating({
    super.key,
    required this.optionsBuilder,
    this.fieldDecoration,
    this.fieldViewBuilder,
    this.optionsViewBuilder,
    this.onSelected,
    this.optionsBoxDecorations,
    this.displayStringForOption = AutoCompletePlus.defaultStringForOption,
    this.optionsMaxHeight = 200,
    this.optionsViewOpenDirection = OptionsViewOpenDirection.down,
    this.maxLines = 1,
    this.minLines,
  }) : typeAutoComplete = TypeAutoComplete.floating,
       fadeTextStyle = const TextStyle(color: Colors.transparent);

  const AutoCompletePlus.fadeAndFloating({
    super.key,
    required this.optionsBuilder,
    this.fieldDecoration,
    this.fieldViewBuilder,
    required this.fadeTextStyle,
    this.optionsViewBuilder,
    this.onSelected,
    this.optionsBoxDecorations,
    this.displayStringForOption = AutoCompletePlus.defaultStringForOption,
    this.optionsMaxHeight = 200,
    this.optionsViewOpenDirection = OptionsViewOpenDirection.down,
    this.maxLines = 1,
    this.minLines,
  }) : typeAutoComplete = TypeAutoComplete.both;

  static String defaultStringForOption(Object value) => value.toString();

  @override
  State<AutoCompletePlus<T>> createState() => _AutoCompletePlusState<T>();
}

class _AutoCompletePlusState<T extends Object>
    extends State<AutoCompletePlus<T>> {
  final _rawKey = GlobalKey();
  final _fadeController = TextEditingController();
  late final TextEditingController _mainController;
  final _mainFocusNode = FocusNode();
  late final bool _usesInlineFade;

  @override
  void initState() {
    _usesInlineFade = widget.typeAutoComplete != TypeAutoComplete.floating;
    _mainController = _usesInlineFade
        ? FadeInlineEditingController<T>(
            fadeTextStyle: widget.fadeTextStyle,
            displayStringForOption: widget.displayStringForOption,
          )
        : TextEditingController();
    super.initState();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _mainFocusNode.dispose();
    _mainController.dispose();
    super.dispose();
  }

  TextFormField _defaultFieldViewBuilder(
    BuildContext context,
    TextEditingController controller,
    FocusNode focusNode,
    void Function() onFieldSubmitted,
    InputDecoration? decoration,
    int? maxLines,
    int? minLines,
  ) => TextFormField(
    controller: controller,
    focusNode: focusNode,
    onFieldSubmitted: (value) => onFieldSubmitted(),
    decoration: decoration,
    maxLines: maxLines,
    minLines: minLines,
  );

  @override
  Widget build(BuildContext context) {
    return RawFadeAutoComplete<T>(
      rawKey: _rawKey,
      decoration: widget.fieldDecoration,
      fadeController: _fadeController,
      fieldViewBuilder: widget.fieldViewBuilder ?? _defaultFieldViewBuilder,
      optionsBuilder: widget.optionsBuilder,
      fadeTextStyle: widget.fadeTextStyle,
      typeAutoComplete: widget.typeAutoComplete,
      displayStringForOption: (Object obj) =>
          widget.displayStringForOption(obj as T),
      optionsViewBuilder: widget.optionsViewBuilder,
      optionsMaxHeight: widget.optionsMaxHeight,
      textEditingController: _mainController,
      focusNode: _mainFocusNode,
      inlineFadeController: _usesInlineFade
          ? (_mainController as FadeInlineEditingController<T>)
          : null,
      onSelected: (T option) {
        final String label = widget.displayStringForOption(option);
        _mainController.text = label;
        _mainController.selection = TextSelection.collapsed(
          offset: label.length,
        );
        if (_usesInlineFade) {
          (_mainController as FadeInlineEditingController<T>).clearSuggestion();
        }
        _fadeController.text = label;
        widget.onSelected?.call(option);
      },
      optionsBoxDecorations: widget.optionsBoxDecorations,
      optionsViewOpenDirection: widget.optionsViewOpenDirection,
      maxLines: widget.maxLines,
      minLines: widget.minLines,
    );
  }
}

class RawFadeAutoComplete<T extends Object> extends RawAutocomplete {
  factory RawFadeAutoComplete({
    Key? key,
    required GlobalKey rawKey,
    BoxDecoration? optionsBoxDecorations,
    required FutureOr<Iterable<T>> Function(TextEditingValue textEditingValue)
    optionsBuilder,
    required InputDecoration? decoration,
    required TextFormField Function(
      BuildContext context,
      TextEditingController controller,
      FocusNode focusNode,
      void Function() onFieldSubmitted,
      InputDecoration? decoration,
      int? maxLines,
      int? minLines,
    )
    fieldViewBuilder,
    Widget Function(BuildContext context, T option)? optionsViewBuilder,
    int? maxLines = 1,
    int? minLines,
    required TextStyle fadeTextStyle,
    required TextEditingController fadeController,
    required TypeAutoComplete typeAutoComplete,
    required AutocompleteOptionToString<T> displayStringForOption,
    required AutocompleteOnSelected<T> onSelected,
    required double optionsMaxHeight,
    required TextEditingController textEditingController,
    required FocusNode focusNode,
    required OptionsViewOpenDirection optionsViewOpenDirection,
    required FadeInlineEditingController<T>? inlineFadeController,
  }) {
    final List<int> optionsGeneration = <int>[0];
    return RawFadeAutoComplete<T>._(
      key: key,
      rawKey: rawKey,
      optionsBoxDecorations: optionsBoxDecorations,
      optionsBuilder: optionsBuilder,
      decoration: decoration,
      fieldViewBuilder: fieldViewBuilder,
      optionsViewBuilder: optionsViewBuilder,
      maxLines: maxLines,
      minLines: minLines,
      fadeTextStyle: fadeTextStyle,
      fadeController: fadeController,
      typeAutoComplete: typeAutoComplete,
      displayStringForOption: displayStringForOption,
      onSelected: onSelected,
      optionsMaxHeight: optionsMaxHeight,
      textEditingController: textEditingController,
      focusNode: focusNode,
      optionsViewOpenDirection: optionsViewOpenDirection,
      inlineFadeController: inlineFadeController,
      optionsGeneration: optionsGeneration,
    );
  }

  RawFadeAutoComplete._({
    super.key,
    required super.optionsViewOpenDirection,
    required GlobalKey rawKey,
    BoxDecoration? optionsBoxDecorations,
    required FutureOr<Iterable<T>> Function(TextEditingValue textEditingValue)
    optionsBuilder,
    required InputDecoration? decoration,
    required TextFormField Function(
      BuildContext context,
      TextEditingController controller,
      FocusNode focusNode,
      void Function() onFieldSubmitted,
      InputDecoration? decoration,
      int? maxLines,
      int? minLines,
    )
    fieldViewBuilder,
    Widget Function(BuildContext context, T option)? optionsViewBuilder,
    int? maxLines = 1,
    int? minLines,
    required TextStyle fadeTextStyle,
    required TextEditingController fadeController,
    required TypeAutoComplete typeAutoComplete,
    required AutocompleteOptionToString<T> displayStringForOption,
    required AutocompleteOnSelected<T> onSelected,
    required double optionsMaxHeight,
    required TextEditingController textEditingController,
    required FocusNode focusNode,
    required FadeInlineEditingController<T>? inlineFadeController,
    required List<int> optionsGeneration,
  }) : super(
         displayStringForOption: (Object value) =>
             displayStringForOption(value as T),
         onSelected: (Object value) => onSelected(value as T),
         textEditingController: textEditingController,
         focusNode: focusNode,
         optionsBuilder: (textEditingValue) async {
           final int generation = ++optionsGeneration[0];
           final Iterable<T> built = await optionsBuilder(textEditingValue);
           final List<T> optionList = built is List<T>
               ? built
               : built.toList(growable: false);
           if (inlineFadeController != null) {
             if (typeAutoComplete == TypeAutoComplete.fade ||
                 (typeAutoComplete == TypeAutoComplete.both &&
                     optionList.isNotEmpty)) {
               inlineFadeController.applyOptions(
                 optionList,
                 generation: generation,
               );
             }
           }
           if (optionList.isEmpty) {
             fadeController.clear();
           } else {
             fadeController.text = displayStringForOption(optionList.first);
           }
           return optionList;
         },
         fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
           void handleSubmitted() {
             final FadeInlineEditingController<T>? inline =
                 inlineFadeController;
             if (inline != null &&
                 typeAutoComplete == TypeAutoComplete.fade &&
                 inline.hasVisibleRemainder &&
                 inline.suggestionOption != null) {
               final T option = inline.suggestionOption!;
               if (inline.completeVisibleSuggestion()) {
                 onSelected(option);
                 return;
               }
             }
             onFieldSubmitted();
           }

           final Widget field = fieldViewBuilder(
             context,
             controller,
             focusNode,
             handleSubmitted,
             decoration,
             maxLines,
             minLines,
           );

           Widget wrapField(Widget child) {
             if (inlineFadeController == null) {
               return child;
             }
             return ListenableBuilder(
               listenable: controller,
               builder: (BuildContext context, Widget? _) => Semantics(
                 textField: true,
                 focusable: true,
                 focused: focusNode.hasFocus,
                 value: controller.text,
                 onTap: () => focusNode.requestFocus(),
                 child: ExcludeSemantics(child: child),
               ),
             );
           }

           return KeyedSubtree(key: rawKey, child: wrapField(field));
         },
         optionsViewBuilder: (context, onSelect, options) {
           if (options.isNotEmpty) {
             SchedulerBinding.instance.addPostFrameCallback((_) {
               fadeController.text = displayStringForOption(options.first as T);
             }, debugLabel: 'RawFadeAutoComplete.seedFadeController');
           }

           return switch (typeAutoComplete) {
             TypeAutoComplete.fade => const SizedBox.shrink(),
             _ => AutoCompletePlusOptions<T>(
               displayStringForOption: displayStringForOption,
               onSelected: (T option) => onSelect(option),
               options: options.cast<T>(),
               maxOptionsHeight: optionsMaxHeight,
               fadeController: fadeController,
               optionsBoxDecorations: optionsBoxDecorations,
               rawKey: rawKey,
               optionsViewOpenDirection: optionsViewOpenDirection,
               inlineFadeController: inlineFadeController,
               optionsViewBuilder:
                   optionsViewBuilder as Widget Function(BuildContext, Object)?,
             ),
           };
         },
       );
}

class AutoCompletePlusOptions<T extends Object> extends StatelessWidget {
  const AutoCompletePlusOptions({
    super.key,
    required this.displayStringForOption,
    required this.onSelected,
    required this.options,
    required this.maxOptionsHeight,
    required this.fadeController,
    required this.rawKey,
    required this.optionsViewOpenDirection,
    this.optionsBoxDecorations,
    this.optionsViewBuilder,
    this.inlineFadeController,
  });
  final BoxDecoration? optionsBoxDecorations;
  final GlobalKey rawKey;
  final OptionsViewOpenDirection optionsViewOpenDirection;
  final TextEditingController fadeController;
  final FadeInlineEditingController<T>? inlineFadeController;

  final AutocompleteOptionToString<T> displayStringForOption;

  final AutocompleteOnSelected<T> onSelected;

  final Iterable<T> options;
  final double maxOptionsHeight;
  final Widget Function(BuildContext context, T option)? optionsViewBuilder;

  @override
  Widget build(BuildContext context) {
    final rawBox = rawKey.currentContext!.findRenderObject() as RenderBox;
    final rawWidth = rawBox.size.width;
    return Material(
      elevation: 4.0,
      child: DecoratedBox(
        decoration: optionsBoxDecorations ?? const BoxDecoration(),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: maxOptionsHeight,
            maxWidth: rawWidth,
          ),
          child: ListView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            itemCount: options.length,
            itemBuilder: (BuildContext context, int index) {
              final option = options.elementAt(index);
              return InkWell(
                onTap: () {
                  onSelected(option);
                },
                child: Builder(
                  builder: (BuildContext context) {
                    final bool highlight =
                        AutocompleteHighlightedOption.of(context) == index;
                    if (highlight) {
                      SchedulerBinding.instance.addPostFrameCallback((
                        Duration timeStamp,
                      ) {
                        Scrollable.ensureVisible(context, alignment: 0.5);
                        fadeController.text = displayStringForOption(option);
                        inlineFadeController?.applyHighlightedOption(option);
                      }, debugLabel: 'AutoCompletePlusOptions.ensureVisible');
                    }
                    return optionsViewBuilder?.call(context, option) ??
                        Container(
                          color: highlight
                              ? Theme.of(context).focusColor
                              : null,
                          padding: const EdgeInsets.all(16.0),
                          child: Text(displayStringForOption(option)),
                        );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
