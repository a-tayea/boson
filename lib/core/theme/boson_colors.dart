import 'package:flutter/material.dart';

/// Light tokens from the design system.
///
/// Ink carries the text and the main buttons. Teal is the particle: it marks
/// the selected option, the stock, and the step an order has reached.
/// Dark tokens are not registered. v1 ships light mode only.
abstract final class BosonColors {
  static const primary = Color(0xFF0F1D33);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = Color(0xFFEEF1F4);
  static const onPrimaryContainer = Color(0xFF0F1D33);

  static const secondary = Color(0xFF0E7C78);
  static const onSecondary = Color(0xFFFFFFFF);
  static const secondaryContainer = Color(0xFFE3F2F1);
  static const onSecondaryContainer = Color(0xFF0F1D33);

  static const surface = Color(0xFFFFFFFF);

  /// The stage behind product photos. Same color as the photo background.
  static const surfaceDim = Color(0xFFEEF1F4);
  static const surfaceContainerLowest = Color(0xFFFFFFFF);

  /// Resting text-field fill.
  static const surfaceContainerLow = Color(0xFFF7F9FA);
  static const surfaceContainer = Color(0xFFEEF1F4);
  static const surfaceContainerHigh = Color(0xFFDDE4EB);

  static const onSurface = Color(0xFF0F1D33);
  static const onSurfaceVariant = Color(0xFF566375);
  static const outline = Color(0xFFC3CDD8);
  static const outlineVariant = Color(0xFFDDE4EB);

  static const inverseSurface = Color(0xFF0F1D33);
  static const onInverseSurface = Color(0xFFFFFFFF);
  static const scrim = Color(0xFF0F1D33);

  static const error = Color(0xFFB3261E);
  static const onError = Color(0xFFFFFFFF);
  static const errorContainer = Color(0xFFFBECEA);
  static const onErrorContainer = Color(0xFF0F1D33);

  static const success = Color(0xFF0E7C78);
  static const onSuccess = Color(0xFFFFFFFF);
  static const successContainer = Color(0xFFE3F2F1);
  static const onSuccessContainer = Color(0xFF0F1D33);

  static const warning = Color(0xFF8A5200);
  static const onWarning = Color(0xFFFFFFFF);
  static const warningContainer = Color(0xFFFBF1DF);
  static const onWarningContainer = Color(0xFF0F1D33);

  static const info = Color(0xFF0E7C78);
  static const onInfo = Color(0xFFFFFFFF);
  static const infoContainer = Color(0xFFE3F2F1);
  static const onInfoContainer = Color(0xFF0F1D33);

  /// The particle on ink: splash, order confirmation, and snackbar action.
  static const particleOnInk = Color(0xFF74D3CA);

  /// Supporting text on ink.
  static const onInkVariant = Color(0xFFB9C6D6);

  /// Label on a disabled control over ink.
  static const disabledOnInk = Color(0xFF93A2B5);

  /// Orbit line on ink.
  static const orbitOnInk = Color(0x4DFFFFFF);

  /// Label on a disabled control.
  static const disabled = Color(0xFF6A7686);

  /// Icon, ring, or border of a disabled control.
  static const disabledIcon = Color(0xFF8D98A6);

  /// Resting page dot under the product photos.
  static const inactiveDot = Color(0xFF9AA7B5);
}
