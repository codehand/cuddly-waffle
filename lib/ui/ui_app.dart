import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import '../i18n/language.dart';
import 'ui_theme.dart';

/// The MaterialApp around the interface. It speaks the current [Language],
/// and says everything anew the moment that changes.
class UiApp extends StatefulWidget {
  const UiApp({super.key, required this.home});

  final Widget home;

  @override
  State<UiApp> createState() => _UiAppState();
}

class _UiAppState extends State<UiApp> with WidgetsBindingObserver {
  final Language _language = Language.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _language.addListener(_sayAnew);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _language.removeListener(_sayAnew);
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) => unawaited(_language.askMac());

  /// Rebuilds everything there is, as a hot reload does: views kept alive
  /// behind the open one, dialogs, menus, tooltips. Nothing loses its state.
  /// The texts come from plain getters, so no widget would know by itself
  /// that they have changed.
  void _sayAnew() {
    void rebuild(Element element) {
      element
        ..markNeedsBuild()
        ..visitChildren(rebuild);
    }

    rebuild(context as Element);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Cuddly Waffle - App Usage Tracker',
    locale: _language.current.locale,
    supportedLocales: [
      for (final language in UiLanguage.values) language.locale,
    ],
    // Flutter's own texts, such as those of the menu for copy and paste.
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: uiTheme(),
    // A new language is there at once, not over a fifth of a second.
    themeAnimationStyle: AnimationStyle.noAnimation,
    home: widget.home,
    debugShowCheckedModeBanner: false,
  );
}

/// showDialog, except that also the words that Flutter adds follow a change of
/// the language: what a screen reader calls the area around the dialog, which
/// closes it.
Future<T?> showUiDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) => Navigator.of(context, rootNavigator: true).push(
  _UiDialogRoute<T>(
    context: context,
    builder: builder,
    barrierDismissible: barrierDismissible,
  ),
);

class _UiDialogRoute<T> extends DialogRoute<T> {
  _UiDialogRoute({
    required super.context,
    required super.builder,
    required super.barrierDismissible,
    // As in showDialog: the Tab key stays in the dialog.
  }) : super(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop);

  @override
  String get barrierLabel =>
      MaterialLocalizations.of(navigator!.context).modalBarrierDismissLabel;
}
