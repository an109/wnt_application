import 'package:flutter/material.dart';

// Shared surface styling for the redesigned screens (Home, Flight…), so the
// raised-card shadow stays identical everywhere.

/// Raised-card shadow: the Figma geometry (X 0, Y 6, blur 24, spread 0)
/// in #E2F6FF at 84% (0xD6 alpha), so white cards lift off the white page.
const List<BoxShadow> kRaisedCardShadow = [
  BoxShadow(
    color: Color(0xD6E2F6FF),
    offset: Offset(0, 6),
    blurRadius: 24,
  ),
];

/// Dark-mode counterpart of [kRaisedCardShadow]: the pale #E2F6FF glow
/// would read as a white halo on the dark page, so cards get a deep, soft
/// shadow plus a faint cool rim light instead.
const List<BoxShadow> kRaisedCardShadowDark = [
  BoxShadow(
    color: Color(0x99000000),
    offset: Offset(0, 8),
    blurRadius: 24,
  ),
  BoxShadow(
    color: Color(0x1456B0FF),
    offset: Offset(0, 0),
    blurRadius: 12,
  ),
];

/// [kRaisedCardShadow] in light mode, [kRaisedCardShadowDark] in dark mode.
List<BoxShadow> raisedCardShadow(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? kRaisedCardShadowDark
        : kRaisedCardShadow;
