import 'package:intl/intl.dart';

/// Formats an integer amount in piasters as English Egyptian pounds.
///
/// 100 piasters are 1 EGP. The pounds are split off the integer and grouped
/// with [NumberFormat] for `en`. The code follows the amount, so 5000
/// piasters is `50.00 EGP`.
///
/// A negative amount is a programming error and throws [ArgumentError].
String formatPiasters(int piasters) {
  if (piasters < 0) {
    throw ArgumentError.value(
      piasters,
      'piasters',
      'A price cannot be negative.',
    );
  }

  final pounds = _enDecimal.format(piasters ~/ 100);
  final fraction = (piasters % 100).toString().padLeft(2, '0');
  return '$pounds.$fraction EGP';
}

/// Pound grouping for `en`. The currency code is appended afterwards because
/// `NumberFormat.currency` for this locale puts `EGP` in front.
final NumberFormat _enDecimal = NumberFormat.decimalPattern('en');
