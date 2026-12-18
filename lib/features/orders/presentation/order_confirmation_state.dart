import 'package:boson/core/error/failure.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:equatable/equatable.dart';

/// What the confirmation route can show for one order id.
sealed class OrderConfirmationState extends Equatable {
  const OrderConfirmationState();

  @override
  List<Object?> get props => const [];
}

/// `GetOrderDetails` is in flight.
final class OrderConfirmationLoading extends OrderConfirmationState {
  /// Creates the loading state.
  const OrderConfirmationLoading();
}

/// The order for this route.
final class OrderConfirmationLoaded extends OrderConfirmationState {
  /// Creates a loaded confirmation for [order].
  const OrderConfirmationLoaded(this.order);

  /// Snapshot order. The route id is [Order.id].
  final Order order;

  @override
  List<Object?> get props => [order];
}

/// The id is missing, belongs to someone else, or is not a uuid.
final class OrderConfirmationNotFound extends OrderConfirmationState {
  /// Creates the not-found state.
  const OrderConfirmationNotFound();
}

/// The load failed for a reason other than not found.
final class OrderConfirmationFailure extends OrderConfirmationState {
  /// Creates a failure state for [failure].
  const OrderConfirmationFailure(this.failure);

  /// Typed failure from `GetOrderDetails`.
  final Failure failure;

  @override
  List<Object?> get props => [failure];
}
