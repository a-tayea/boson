/// A typed operational failure returned across the repository boundary.
///
/// Programming errors are not failures. They propagate so the bug stays
/// visible.
sealed class Failure {
  const Failure();
}

/// The request did not complete because the network failed or timed out.
final class NetworkFailure extends Failure {
  const NetworkFailure();
}

/// Authentication was missing or rejected.
final class AuthFailure extends Failure {
  const AuthFailure();
}

/// The request failed a business rule such as a required field or quantity.
final class ValidationFailure extends Failure {
  const ValidationFailure();
}

/// The server failed, or a database error has no mapped hint.
final class ServerFailure extends Failure {
  const ServerFailure();
}

/// The variant is unavailable or does not have enough stock.
final class StockFailure extends Failure {
  const StockFailure();
}

/// The server total no longer matches the total the client expected.
final class PriceChangedFailure extends Failure {
  const PriceChangedFailure();
}

/// The requested row does not exist.
final class NotFoundFailure extends Failure {
  const NotFoundFailure();
}

/// An operational exception outside the known set.
final class UnexpectedFailure extends Failure {
  const UnexpectedFailure();
}
