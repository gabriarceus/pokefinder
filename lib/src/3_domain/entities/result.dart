/// Outcome of an operation that either succeeds with [T] or fails with [F].
sealed class Result<T, F> {
  const Result();

  /// Whether this result holds a success value.
  bool get isOk => this is Ok<T, F>;

  /// Whether this result holds a failure value.
  bool get isErr => this is Err<T, F>;
}

/// Successful [Result] carrying [value].
final class Ok<T, F> extends Result<T, F> {
  const Ok(this.value);

  final T value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Ok<T, F> && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'Ok($value)';
}

/// Failed [Result] carrying [failure].
final class Err<T, F> extends Result<T, F> {
  const Err(this.failure);

  final F failure;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Err<T, F> && other.failure == failure;

  @override
  int get hashCode => failure.hashCode;

  @override
  String toString() => 'Err($failure)';
}
