import 'package:boson/core/theme/boson_colors.dart';
import 'package:flutter/services.dart';

/// Dark status icons over the white pages.
const bosonSystemBars = SystemUiOverlayStyle(
  statusBarColor: Color(0x00000000),
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: BosonColors.surface,
  systemNavigationBarIconBrightness: Brightness.dark,
);

/// Light status icons over ink, at the top of the page only.
const bosonStatusBarOnInk = SystemUiOverlayStyle(
  statusBarColor: Color(0x00000000),
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: BosonColors.surface,
  systemNavigationBarIconBrightness: Brightness.dark,
);

/// Light icons in both bars, for a page that is ink from edge to edge.
const bosonSystemBarsOnInk = SystemUiOverlayStyle(
  statusBarColor: Color(0x00000000),
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: BosonColors.primary,
  systemNavigationBarIconBrightness: Brightness.light,
);
