import 'package:flutter/foundation.dart';

/// Keeps the router on the splash until it has been seen for a moment.
///
/// The splash page releases it. It never starts holding again, so later
/// visits to the splash leave as soon as the session is known.
class SplashHold extends ChangeNotifier {
  /// True while the router should stay on the splash.
  bool get isHolding => _isHolding;
  bool _isHolding = true;

  /// Lets the router leave the splash.
  void release() {
    if (!_isHolding) {
      return;
    }
    _isHolding = false;
    notifyListeners();
  }
}
