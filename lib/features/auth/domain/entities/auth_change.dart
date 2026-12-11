import 'package:boson/features/auth/domain/entities/app_user.dart';

/// A session change the rest of the app is allowed to see.
///
/// GoTrue event names stay in the data layer. This type is the snapshot or
/// the later change, with an [AppUser] when a session is present.
sealed class AuthChange {
  const AuthChange();
}

/// The startup snapshot.
///
/// [user] is null when no session was stored. A later session event is not
/// represented by this type.
final class AuthChangeInitial extends AuthChange {
  /// Creates a startup snapshot.
  const AuthChangeInitial(this.user);

  /// The restored user, or null when signed out at startup.
  final AppUser? user;

  @override
  bool operator ==(Object other) {
    return other is AuthChangeInitial && other.user == user;
  }

  @override
  int get hashCode => Object.hash(runtimeType, user);
}

/// A session was created by sign-in, confirmation, or an equivalent event.
final class AuthChangeSignedIn extends AuthChange {
  /// Creates a signed-in change for [user].
  const AuthChangeSignedIn(this.user);

  /// Identity taken from the session.
  final AppUser user;

  @override
  bool operator ==(Object other) {
    return other is AuthChangeSignedIn && other.user == user;
  }

  @override
  int get hashCode => Object.hash(runtimeType, user);
}

/// A recovery session was created.
///
/// This is a real session. It is not a normal sign-in. [attempt] identifies
/// the reset that produced this session. It is null when the event was not
/// bound to the exchange that returned that session.
final class AuthChangeRecovery extends AuthChange {
  /// Creates a recovery change for [user].
  const AuthChangeRecovery(
    this.user, {
    required this.attempt,
    required this.isLatestAttempt,
  });

  /// Identity taken from the recovery session.
  final AppUser user;

  /// Verifier write that created this session, or null when it was not bound.
  final int? attempt;

  /// True when [attempt] was still the newest verifier write at bind time.
  final bool isLatestAttempt;

  @override
  bool operator ==(Object other) {
    return other is AuthChangeRecovery &&
        other.user == user &&
        other.attempt == attempt &&
        other.isLatestAttempt == isLatestAttempt;
  }

  @override
  int get hashCode => Object.hash(runtimeType, user, attempt, isLatestAttempt);
}

/// The access token was refreshed.
final class AuthChangeRefreshed extends AuthChange {
  /// Creates a refresh change for [user].
  const AuthChangeRefreshed(this.user);

  /// Identity taken from the refreshed session.
  final AppUser user;

  @override
  bool operator ==(Object other) {
    return other is AuthChangeRefreshed && other.user == user;
  }

  @override
  int get hashCode => Object.hash(runtimeType, user);
}

/// The current session's user record changed.
final class AuthChangeUserUpdated extends AuthChange {
  /// Creates a user-updated change for [user].
  const AuthChangeUserUpdated(this.user);

  /// Identity taken from the updated session.
  final AppUser user;

  @override
  bool operator ==(Object other) {
    return other is AuthChangeUserUpdated && other.user == user;
  }

  @override
  int get hashCode => Object.hash(runtimeType, user);
}

/// The local session ended.
final class AuthChangeSignedOut extends AuthChange {
  /// Creates a signed-out change.
  const AuthChangeSignedOut();

  @override
  bool operator ==(Object other) => other is AuthChangeSignedOut;

  @override
  int get hashCode => runtimeType.hashCode;
}
