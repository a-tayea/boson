/// Seeded rating summary on a product.
///
/// [average] is null exactly when [count] is 0. That is the "No ratings yet"
/// case. The database check is the same rule.
final class ProductRating {
  /// Creates a rating pair.
  ///
  /// A count of 0 with an average, or a positive count without one, fails
  /// the assert. Rows that break the rule are rejected earlier, at the parser.
  const ProductRating({required this.average, required this.count})
    : assert(count >= 0, 'Rating count cannot be negative.'),
      assert(
        (count == 0 && average == null) || (count > 0 && average != null),
        'Rating average is null exactly when the count is 0.',
      ),
      assert(
        average == null || (average >= 0 && average <= 5),
        'Rating average must be from 0 to 5.',
      );

  /// Mean rating from 0 to 5, or null when nothing has been rated.
  final double? average;

  /// Number of ratings. Zero means [average] is null.
  final int count;

  /// True when [count] is greater than zero.
  bool get hasRatings => count > 0;

  @override
  bool operator ==(Object other) {
    return other is ProductRating &&
        other.average == average &&
        other.count == count;
  }

  @override
  int get hashCode => Object.hash(average, count);
}
