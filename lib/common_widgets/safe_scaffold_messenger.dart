import 'package:flutter/material.dart';

import '../core/error/api_error.dart';

/// The app's snackbar host. Every `ScaffoldMessenger.of(context).showSnackBar`
/// in the app goes through it, and the text is cleaned with
/// [ApiError.sanitize] before it is shown: Dio's developer paragraphs
/// ("This exception was thrown because the response has a status code of
/// 401…"), supplier names such as Akbar, raw exceptions and server internals
/// become a short, formal sentence. Ordinary messages are shown unchanged.
///
/// Placed in `MaterialApp.builder`, so it sits above every route and is the
/// messenger every Scaffold finds.
class SafeScaffoldMessenger extends ScaffoldMessenger {
  const SafeScaffoldMessenger({super.key, required super.child});

  @override
  ScaffoldMessengerState createState() => _SafeScaffoldMessengerState();
}

class _SafeScaffoldMessengerState extends ScaffoldMessengerState {
  @override
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSnackBar(
    SnackBar snackBar, {
    AnimationStyle? snackBarAnimationStyle,
  }) {
    return super.showSnackBar(
      cleanSnackBar(snackBar),
      snackBarAnimationStyle: snackBarAnimationStyle,
    );
  }
}

/// [snackBar] with every message text in it cleaned; the same instance when
/// nothing needed changing.
@visibleForTesting
SnackBar cleanSnackBar(SnackBar snackBar) {
  final content = _clean(snackBar.content);
  if (identical(content, snackBar.content)) return snackBar;
  return SnackBar(
    key: snackBar.key,
    content: content,
    backgroundColor: snackBar.backgroundColor,
    elevation: snackBar.elevation,
    margin: snackBar.margin,
    padding: snackBar.padding,
    width: snackBar.width,
    shape: snackBar.shape,
    hitTestBehavior: snackBar.hitTestBehavior,
    behavior: snackBar.behavior,
    action: snackBar.action,
    actionOverflowThreshold: snackBar.actionOverflowThreshold,
    showCloseIcon: snackBar.showCloseIcon,
    closeIconColor: snackBar.closeIconColor,
    duration: snackBar.duration,
    persist: snackBar.persist,
    animation: snackBar.animation,
    onVisible: snackBar.onVisible,
    dismissDirection: snackBar.dismissDirection,
    clipBehavior: snackBar.clipBehavior,
  );
}

/// Cleans the text of a [Text], also inside the simple wrappers snackbars
/// use (Row, Padding, Expanded, Flexible). Anything else is left as it is.
Widget _clean(Widget w) {
  if (w is Text && w.data != null) {
    final cleaned = ApiError.sanitize(w.data!);
    if (cleaned == w.data) return w;
    return Text(
      cleaned,
      key: w.key,
      style: w.style,
      strutStyle: w.strutStyle,
      textAlign: w.textAlign,
      textDirection: w.textDirection,
      locale: w.locale,
      softWrap: w.softWrap,
      overflow: w.overflow,
      textScaler: w.textScaler,
      maxLines: w.maxLines,
      semanticsLabel: null,
      textWidthBasis: w.textWidthBasis,
      textHeightBehavior: w.textHeightBehavior,
      selectionColor: w.selectionColor,
    );
  }
  if (w is Padding && w.child != null) {
    final c = _clean(w.child!);
    return identical(c, w.child) ? w : Padding(key: w.key, padding: w.padding, child: c);
  }
  if (w is Expanded) {
    final c = _clean(w.child);
    return identical(c, w.child) ? w : Expanded(key: w.key, flex: w.flex, child: c);
  }
  if (w is Flexible) {
    final c = _clean(w.child);
    return identical(c, w.child) ? w : Flexible(key: w.key, flex: w.flex, fit: w.fit, child: c);
  }
  if (w is Row) {
    final children = w.children.map(_clean).toList();
    var changed = false;
    for (var i = 0; i < children.length; i++) {
      if (!identical(children[i], w.children[i])) changed = true;
    }
    if (!changed) return w;
    return Row(
      key: w.key,
      mainAxisAlignment: w.mainAxisAlignment,
      mainAxisSize: w.mainAxisSize,
      crossAxisAlignment: w.crossAxisAlignment,
      textDirection: w.textDirection,
      verticalDirection: w.verticalDirection,
      textBaseline: w.textBaseline,
      spacing: w.spacing,
      children: children,
    );
  }
  return w;
}
