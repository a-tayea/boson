import 'package:equatable/equatable.dart';

/// A catalog list command.
sealed class ProductListEvent extends Equatable {
  const ProductListEvent();

  @override
  List<Object?> get props => const [];
}

/// Loads categories and the newest-first listing.
///
/// A null [categorySlug] is Home. A slug is the category route.
final class ProductListRequested extends ProductListEvent {
  /// Creates a load for [categorySlug], or for the whole catalog when null.
  const ProductListRequested({this.categorySlug});

  /// Category route slug, or null for Home.
  final String? categorySlug;

  @override
  List<Object?> get props => [categorySlug];
}

/// Repeats the slug from the current failure.
final class ProductListRetried extends ProductListEvent {
  /// Creates a retry.
  const ProductListRetried();
}
