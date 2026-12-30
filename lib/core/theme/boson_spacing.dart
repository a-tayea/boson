/// Spacing and corner radii from the design system, in logical pixels.
abstract final class BosonSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const section = 36.0;
  static const touchTarget = 48.0;
  static const pageMargin = 20.0;

  /// Height of text fields and full-width buttons.
  static const control = 54.0;
}

/// Corner radii. Circles are kept for the particle and its orbit.
abstract final class BosonRadii {
  static const xs = 4.0;
  static const sm = 8.0;

  /// Chips, list controls, and small thumbnails.
  static const md = 12.0;

  /// Buttons, text fields, and notices.
  static const control = 14.0;
  static const lg = 16.0;

  /// The stage behind a product photo, and tonal panels.
  static const stage = 20.0;
  static const xl = 24.0;

  /// Dialogs and the cart total.
  static const panel = 26.0;
  static const sheet = 28.0;
}
