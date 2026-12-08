import 'failure.dart';

/// The outcome of an operation that can fail in a typed way.
///
/// [Err] is not named `Failure`, so it does not collide with the error base.
sealed class Result<T> {
  const Result();
}

/// A completed operation.
final class Ok<T> extends Result<T> {
  const Ok(this.value);

  final T value;
}

/// An operation that failed with a [Failure].
final class Err<T> extends Result<T> {
  const Err(this.failure);

  final Failure failure;
}
