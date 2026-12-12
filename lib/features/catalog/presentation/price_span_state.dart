import 'package:boson/features/catalog/presentation/price_span.dart';
import 'package:equatable/equatable.dart';

/// The price slider's domain for the open filter sheet.
sealed class PriceSpanState extends Equatable {
  const PriceSpanState();

  @override
  List<Object?> get props => const [];
}

/// The unpaged read is in flight.
final class PriceSpanLoading extends PriceSpanState {
  /// Creates the loading state.
  const PriceSpanLoading();
}

/// [span] is the min and max from-price for the current category and search.
final class PriceSpanReady extends PriceSpanState {
  /// Creates a ready span.
  const PriceSpanReady(this.span);

  /// Whole-pound domain. Dragging does not replace it.
  final PriceSpan span;

  @override
  List<Object?> get props => [span];
}

/// The read succeeded and returned no listings.
final class PriceSpanEmpty extends PriceSpanState {
  /// Creates the empty state.
  const PriceSpanEmpty();
}

/// The read failed. Category and availability can still be applied.
final class PriceSpanFailure extends PriceSpanState {
  /// Creates the failure state.
  const PriceSpanFailure();
}
