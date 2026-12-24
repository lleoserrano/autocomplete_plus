import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

enum TypeAutoComplete { fade, floating, both }

/// Tracks which options request still counts (package-internal).
class _OptionsEditingController extends TextEditingController {
  _OptionsEditingController({required this._focusNode}) {
    _focusNode.addListener(_onFocusChange);
  }

  final FocusNode _focusNode;

  int _optionsCallSeq = 0;

  /// Set while the user has dismissed the list; completes when it may reopen.
  Completer<void>? _dismissal;

  String? _lastOptionsText;

  /// Returns the highlighted option. Null while the list is closed or changing.
  Object? Function()? highlightedOption;

  /// How many times an option was selected.
  int get selectionCount => _selectionCount;
  int _selectionCount = 0;

  /// Whether the text changed after the last selection.
  bool changedSinceSelection = false;

  /// Returns the id of a new options request, or null when [typed] did not
  /// change. RawAutocomplete calls its optionsBuilder on every controller
  /// notification, also when only the suggestion or the caret changed, and
  /// ignores those results.
  int? beginOptionsCall(String typed) {
    if (typed == _lastOptionsText) {
      return null;
    }
    _lastOptionsText = typed;
    changedSinceSelection = true;
    _dismissal = null;
    return ++_optionsCallSeq;
  }

  /// Whether [generation] is the latest request, so its result still counts.
  bool isCurrentOptionsCall(int generation) => generation == _optionsCallSeq;

  /// While the user has dismissed the list, completes when it reopens.
  Future<void>? get dismissal => _dismissal?.future;

  /// Holds results that are still loading, because the user dismissed the list.
  void dismissOptions() {
    _dismissal ??= Completer<void>();
    highlightedOption = null;
  }

  /// Lets held results through, because the list is open again.
  void resumeOptions() {
    _dismissal?.complete();
    _dismissal = null;
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus) {
      resumeOptions();
    } else {
      highlightedOption = null;
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    super.dispose();
  }

  /// Puts the text of a selected option in the field. It is not typed text, so
  /// it requests no options, and requests that are still loading no longer
  /// count. RawAutocomplete compares later changes with this text too, even
  /// when `onSelected` changes the field again.
  void select(String label) {
    _lastOptionsText = label;
    value = TextEditingValue(
      text: label,
      selection: TextSelection.collapsed(offset: label.length),
    );
    _optionsCallSeq++;
    _selectionCount++;
    changedSinceSelection = false;
    _dismissal = null;
    highlightedOption = null;
  }
}

/// Paints the untyped suggestion suffix inside [EditableText] (package-internal).
class _FadeInlineEditingController<T extends Object>
    extends _OptionsEditingController {
  _FadeInlineEditingController({
    required this._fadeTextStyle,
    required this._displayStringForOption,
    required super.focusNode,
  });

  TextStyle _fadeTextStyle;
  String Function(T) _displayStringForOption;

  T? _suggestionOption;

  void updateAppearance({
    required TextStyle fadeTextStyle,
    required String Function(T) displayStringForOption,
  }) {
    // Called while the parent rebuilds, which also rebuilds the field.
    _fadeTextStyle = fadeTextStyle;
    _displayStringForOption = displayStringForOption;
  }

  T? get suggestionOption => _suggestionOption;

  String? get suggestionText => _suggestionOption == null
      ? null
      : _displayStringForOption(_suggestionOption as T);

  void applyOptions(Iterable<T> options) {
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

  @override
  void dismissOptions() {
    super.dismissOptions();
    clearSuggestion();
  }

  @override
  void select(String label) {
    super.select(label);
    clearSuggestion();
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
    // Text fields rebuild when their focus changes. A custom field may not use
    // this focus node; then its focus is not known.
    if (_focusNode.context != null && !_focusNode.hasFocus) {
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
    select(suggestion);
    return true;
  }

  @override
  set value(TextEditingValue newValue) {
    super.value = _clampToTypedPortion(newValue);
  }

  /// The remainder is laid out as real text, so taps and gestures can produce
  /// offsets inside it. Move those back to the end of the typed text.
  TextEditingValue _clampToTypedPortion(TextEditingValue input) {
    final int length = input.text.length;
    final TextSelection selection = input.selection;
    if (selection.baseOffset <= length && selection.extentOffset <= length) {
      return input;
    }
    return input.copyWith(
      selection: selection.copyWith(
        baseOffset: math.min(selection.baseOffset, length),
        extentOffset: math.min(selection.extentOffset, length),
      ),
    );
  }

  bool _remainderHidden = false;

  /// Runs [action] while the field is laid out with only the typed text.
  /// EditableText finds words and lines in the drawn text, so with the
  /// remainder it would compute offsets that the typed text does not have.
  Object? withoutRemainder(EditableTextState field, Object? Function() action) {
    final RenderEditable editable = field.renderEditable;
    _remainderHidden = true;
    try {
      editable.text = field.buildTextSpan();
      // Lays out the new text now instead of in the next frame.
      editable.getLocalRectForCaret(const TextPosition(offset: 0));
      return action();
    } finally {
      _remainderHidden = false;
      editable.text = field.buildTextSpan();
    }
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (_remainderHidden || !hasVisibleRemainder) {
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
      // Screen readers must not read the suggestion as typed text.
      semanticsLabel: '',
      style: _fadeTextStyle,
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

/// Runs EditableText's own action for [T] without the drawn remainder.
class _TypedTextAction<T extends Intent> extends ContextAction<T> {
  _TypedTextAction(this._controller);

  final _FadeInlineEditingController<Object> _controller;

  @override
  Object? invoke(T intent, [BuildContext? context]) {
    final EditableTextState? field = context
        ?.findAncestorStateOfType<EditableTextState>();
    if (field == null || field.widget.controller != _controller) {
      return callingAction?.invoke(intent);
    }
    return _controller.withoutRemainder(
      field,
      () => callingAction?.invoke(intent),
    );
  }

  @override
  bool isEnabled(T intent, [BuildContext? context]) =>
      callingAction?.isEnabled(intent) ?? false;

  @override
  bool get isActionEnabled => callingAction?.isActionEnabled ?? false;

  @override
  bool consumesKey(T intent) => callingAction?.consumesKey(intent) ?? true;
}

/// The EditableText actions that find words or lines in the drawn text. The
/// others only read the typed text. All stay overridable, so an app can still
/// replace them.
Map<Type, Action<Intent>> _typedTextActions(
  BuildContext context,
  _FadeInlineEditingController<Object> controller,
) {
  Action<T> action<T extends Intent>() => Action<T>.overridable(
    context: context,
    defaultAction: _TypedTextAction<T>(controller),
  );
  // callingAction needs the type that EditableText declares, which is the
  // supertype for vertical moves.
  return <Type, Action<Intent>>{
    DeleteToNextWordBoundaryIntent: action<DeleteToNextWordBoundaryIntent>(),
    DeleteToLineBreakIntent: action<DeleteToLineBreakIntent>(),
    ExtendSelectionToNextWordBoundaryIntent:
        action<ExtendSelectionToNextWordBoundaryIntent>(),
    ExtendSelectionToNextWordBoundaryOrCaretLocationIntent:
        action<ExtendSelectionToNextWordBoundaryOrCaretLocationIntent>(),
    ExtendSelectionToLineBreakIntent:
        action<ExtendSelectionToLineBreakIntent>(),
    ExtendSelectionVerticallyToAdjacentLineIntent:
        action<DirectionalCaretMovementIntent>(),
    ExtendSelectionVerticallyToAdjacentPageIntent:
        action<DirectionalCaretMovementIntent>(),
    ExpandSelectionToLineBreakIntent:
        action<ExpandSelectionToLineBreakIntent>(),
  };
}

_OptionsEditingController? _requestsOf(TextEditingController controller) =>
    controller is _OptionsEditingController ? controller : null;

_FadeInlineEditingController<T>? _inlineFadeOf<T extends Object>(
  TextEditingController controller,
) => controller is _FadeInlineEditingController<T> ? controller : null;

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
  late final _OptionsEditingController _mainController;
  final _mainFocusNode = FocusNode();
  late final bool _usesInlineFade;

  @override
  void initState() {
    _usesInlineFade = widget.typeAutoComplete != TypeAutoComplete.floating;
    _mainController = _usesInlineFade
        ? _FadeInlineEditingController<T>(
            fadeTextStyle: widget.fadeTextStyle,
            displayStringForOption: widget.displayStringForOption,
            focusNode: _mainFocusNode,
          )
        : _OptionsEditingController(focusNode: _mainFocusNode);
    super.initState();
  }

  @override
  void didUpdateWidget(covariant AutoCompletePlus<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_usesInlineFade) {
      return;
    }
    final _FadeInlineEditingController<T> inline =
        _mainController as _FadeInlineEditingController<T>;
    if (oldWidget.fadeTextStyle != widget.fadeTextStyle ||
        oldWidget.displayStringForOption != widget.displayStringForOption) {
      inline.updateAppearance(
        fadeTextStyle: widget.fadeTextStyle,
        displayStringForOption: widget.displayStringForOption,
      );
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _mainController.dispose();
    _mainFocusNode.dispose();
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
      onSelected: (T option) {
        final String label = widget.displayStringForOption(option);
        _mainController.select(label);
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
  RawFadeAutoComplete({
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
  }) : super(
         displayStringForOption: (Object value) =>
             displayStringForOption(value as T),
         onSelected: (Object value) => onSelected(value as T),
         textEditingController: textEditingController,
         focusNode: focusNode,
         optionsBuilder: (textEditingValue) async {
           final _FadeInlineEditingController<T>? inline = _inlineFadeOf<T>(
             textEditingController,
           );
           final _OptionsEditingController? requests = _requestsOf(
             textEditingController,
           );
           final int? generation = requests?.beginOptionsCall(
             textEditingValue.text,
           );
           if (requests != null && generation == null) {
             return _ignoredOptions<T>();
           }
           final Iterable<T> built = await optionsBuilder(textEditingValue);
           final List<T> optionList = built is List<T>
               ? built
               : built.toList(growable: false);
           if (requests != null) {
             while (requests.isCurrentOptionsCall(generation!) &&
                 requests.dismissal != null) {
               await requests.dismissal;
             }
             if (!requests.isCurrentOptionsCall(generation)) {
               return _ignoredOptions<T>();
             }
             requests.highlightedOption = null;
           }
           // The field was removed while the options were loading.
           if (rawKey.currentContext == null) {
             return optionList;
           }
           inline?.applyOptions(optionList);
           if (optionList.isEmpty) {
             fadeController.clear();
           } else {
             fadeController.text = displayStringForOption(optionList.first);
           }
           return optionList;
         },
         fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
           void handleSubmitted() {
             final _FadeInlineEditingController<T>? inline = _inlineFadeOf<T>(
               textEditingController,
             );
             if (inline == null || typeAutoComplete != TypeAutoComplete.fade) {
               _selectFromList<T>(
                 rawKey: rawKey,
                 controller: textEditingController,
                 displayStringForOption: displayStringForOption,
                 select: onFieldSubmitted,
                 onSelected: onSelected,
               );
               return;
             }
             // There is no visible list, so only a drawn suggestion counts.
             // RawAutocomplete would select its first option anyway.
             final T? option = inline.suggestionOption;
             if (option != null && inline.completeVisibleSuggestion()) {
               onSelected(option);
             }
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

           final _OptionsEditingController? requests = _requestsOf(
             textEditingController,
           );
           final _FadeInlineEditingController<T>? inline = _inlineFadeOf<T>(
             textEditingController,
           );
           return KeyedSubtree(
             key: rawKey,
             child: requests == null
                 ? field
                 : Actions(
                     actions: <Type, Action<Intent>>{
                       if (inline != null)
                         ..._typedTextActions(context, inline),
                       if (typeAutoComplete != TypeAutoComplete.fade)
                         DismissIntent: CallbackAction<DismissIntent>(
                           onInvoke: (DismissIntent intent) {
                             requests.dismissOptions();
                             // RawAutocomplete closes the list.
                             return Actions.invoke(
                               rawKey.currentContext!,
                               intent,
                             );
                           },
                         ),
                     },
                     child: field,
                   ),
           );
         },
         optionsViewBuilder: (context, onSelect, options) {
           if (options.isNotEmpty) {
             SchedulerBinding.instance.addPostFrameCallback((_) {
               fadeController.text = displayStringForOption(options.first as T);
             }, debugLabel: 'RawFadeAutoComplete.seedFadeController');
           }

           if (typeAutoComplete == TypeAutoComplete.fade) {
             return const SizedBox.shrink();
           }
           final _FadeInlineEditingController<T>? inline = _inlineFadeOf<T>(
             textEditingController,
           );
           // This only runs while the list is open.
           _requestsOf(textEditingController)
             ?..resumeOptions()
             ..highlightedOption = () => context.mounted
                 ? options.elementAt(
                     context
                         .getInheritedWidgetOfExactType<
                           AutocompleteHighlightedOption
                         >()!
                         .notifier!
                         .value,
                   )
                 : null;
           return AutoCompletePlusOptions<T>(
             displayStringForOption: displayStringForOption,
             onSelected: (T option) => _selectFromList<T>(
               rawKey: rawKey,
               controller: textEditingController,
               displayStringForOption: displayStringForOption,
               tapped: option,
               select: () => onSelect(option),
               onSelected: onSelected,
             ),
             options: options.cast<T>(),
             maxOptionsHeight: optionsMaxHeight,
             fadeController: fadeController,
             optionsBoxDecorations: optionsBoxDecorations,
             rawKey: rawKey,
             optionsViewOpenDirection: optionsViewOpenDirection,
             onOptionHighlighted: inline?.applyHighlightedOption,
             optionsViewBuilder: optionsViewBuilder == null
                 ? null
                 : (BuildContext context, Object option) =>
                       optionsViewBuilder(context, option as T),
           );
         },
       );
}

/// Runs RawAutocomplete's [select]. It ignores the option that was selected
/// last until new options arrive, also when the text changed in the meantime.
/// In that case this selects the [tapped] or highlighted option itself.
void _selectFromList<T extends Object>({
  required GlobalKey rawKey,
  required TextEditingController controller,
  required AutocompleteOptionToString<T> displayStringForOption,
  required VoidCallback select,
  required AutocompleteOnSelected<T> onSelected,
  T? tapped,
}) {
  final _OptionsEditingController? requests = _requestsOf(controller);
  final Object? highlighted = requests?.highlightedOption?.call();
  final int? selectionCount = requests?.selectionCount;
  select();
  if (requests == null ||
      highlighted == null ||
      requests.selectionCount != selectionCount) {
    return;
  }
  final T option = tapped ?? highlighted as T;
  if (!requests.changedSinceSelection &&
      controller.text == displayStringForOption(option)) {
    return;
  }
  // RawAutocomplete closes its list.
  Actions.invoke(rawKey.currentContext!, const DismissIntent());
  onSelected(option);
  // Like after its own selection, the list stays closed when onSelected
  // changes the text.
  requests.dismissOptions();
}

/// Never completes, so RawAutocomplete keeps its options and its list as is.
Future<Iterable<T>> _ignoredOptions<T extends Object>() =>
    Completer<Iterable<T>>().future;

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
    this.onOptionHighlighted,
  });
  final BoxDecoration? optionsBoxDecorations;
  final GlobalKey rawKey;
  final OptionsViewOpenDirection optionsViewOpenDirection;
  final TextEditingController fadeController;

  /// Called after the frame in which an option is the highlighted one.
  final ValueChanged<T>? onOptionHighlighted;

  final AutocompleteOptionToString<T> displayStringForOption;

  final AutocompleteOnSelected<T> onSelected;

  final Iterable<T> options;
  final double maxOptionsHeight;
  final Widget Function(BuildContext context, T option)? optionsViewBuilder;

  @override
  Widget build(BuildContext context) {
    final int highlightedIndex = AutocompleteHighlightedOption.of(context);
    if (onOptionHighlighted != null && highlightedIndex < options.length) {
      final T highlightedOption = options.elementAt(highlightedIndex);
      SchedulerBinding.instance.addPostFrameCallback((_) {
        onOptionHighlighted!(highlightedOption);
      }, debugLabel: 'AutoCompletePlusOptions.onOptionHighlighted');
    }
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
