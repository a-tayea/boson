import 'package:flutter/material.dart';

/// Calm Premium light tokens from the design system.
///
/// Dark tokens are not registered. v1 ships light mode only.
abstract final class BosonColors {
  static const primary = Color(0xFF233A5E);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = Color(0xFFD6E3FF);
  static const onPrimaryContainer = Color(0xFF001B3D);

  static const secondary = Color(0xFF2A6768);
  static const onSecondary = Color(0xFFFFFFFF);
  static const secondaryContainer = Color(0xFFB1EDEE);
  static const onSecondaryContainer = Color(0xFF002020);

  static const surface = Color(0xFFFFFFFF);
  static const surfaceDim = Color(0xFFF7F8FA);
  static const surfaceContainerLowest = Color(0xFFFFFFFF);
  static const surfaceContainerLow = Color(0xFFF7F8FA);
  static const surfaceContainer = Color(0xFFEFF0F9);
  static const surfaceContainerHigh = Color(0xFFE5EAF0);

  static const onSurface = Color(0xFF1C2633);
  static const onSurfaceVariant = Color(0xFF545F6E);
  static const outline = Color(0xFF758191);
  static const outlineVariant = Color(0xFFE5EAF0);

  static const inverseSurface = Color(0xFF1C2633);
  static const onInverseSurface = Color(0xFFF7F8FA);
  static const scrim = Color(0xFF000000);

  static const error = Color(0xFFB91C1C);
  static const onError = Color(0xFFFFFFFF);
  static const errorContainer = Color(0xFFFEE2E2);
  static const onErrorContainer = Color(0xFF450A0A);

  static const success = Color(0xFF15803D);
  static const onSuccess = Color(0xFFFFFFFF);
  static const successContainer = Color(0xFFDCFCE7);
  static const onSuccessContainer = Color(0xFF052E16);

  static const warning = Color(0xFFB45309);
  static const onWarning = Color(0xFFFFFFFF);
  static const warningContainer = Color(0xFFFEF3C7);
  static const onWarningContainer = Color(0xFF451A03);

  static const info = Color(0xFF1D4ED8);
  static const onInfo = Color(0xFFFFFFFF);
  static const infoContainer = Color(0xFFDBEAFE);
  static const onInfoContainer = Color(0xFF1E3A8A);

  /// Snackbar action on the inverse surface. The component spec uses this
  /// teal; it is not a light-scheme role.
  static const snackbarAction = Color(0xFF7AB5B6);
}
