import 'dart:async';

import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/auth/domain/entities/app_user.dart';
import 'package:boson/features/auth/domain/entities/auth_change.dart';
import 'package:boson/features/auth/domain/entities/sign_up_outcome.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Session state machine.
///
/// Commands and the domain session stream meet here. GoTrue types do not.
/// The startup snapshot closes when a later session event is observed, before
/// that event is queued, so a delayed null snapshot cannot erase a sign-in.
final class AuthBloc extends Bloc<AuthEvent, AuthState> {
  /// Listens to [watchAuthChanges] immediately.
  ///
  /// The in-memory session is not read here. [BootstrapTimedOut] does that
  /// only while the state is still [AuthInitial].
  AuthBloc({
    required SignIn signIn,
    required SignUp signUp,
    required SignOut signOut,
    required UpdatePassword updatePassword,
    required GetCurrentUser getCurrentUser,
    required WatchAuthChanges watchAuthChanges,
  }) : super(const AuthInitial()) {
    _signIn = signIn;
    _signUp = signUp;
    _signOut = signOut;
    _updatePassword = updatePassword;
    _getCurrentUser = getCurrentUser;
    on<SignInRequested>(_onSignIn);
    on<SignUpRequested>(_onSignUp);
    on<SignOutRequested>(_onSignOut);
    on<UpdatePasswordRequested>(_onUpdatePassword);
    on<BootstrapTimedOut>(_onBootstrapTimedOut);
    on<AuthStateChanged>(_onAuthStateChanged);
    _subscription = watchAuthChanges().listen(
      _observe,
      // A refresh failure is delivered here and does not clear the session.
      // Session loss arrives as a separate signed-out change. The auth client
      // logs the error only when Supabase debug logging is enabled.
      onError: (_, _) {},
    );
  }

  late final SignIn _signIn;
  late final SignUp _signUp;
  late final SignOut _signOut;
  late final UpdatePassword _updatePassword;
  late final GetCurrentUser _getCurrentUser;

  late final StreamSubscription<AuthChange> _subscription;

  /// Commands that start after a snapshot was queued make that snapshot stale.
  var _generation = 0;

  var _snapshotOpen = true;

  _CommandKind? _latestCommand;

  /// Generation of the sign-in, sign-up, or password update inside the SDK.
  int? _sessionCallGeneration;

  Future<void>? _sessionCall;

  /// Generation of the sign-out call inside the SDK.
  int? _signOutCallGeneration;

  Future<void>? _signOutCall;

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }

  void _observe(AuthChange change) {
    if (change is AuthChangeInitial) {
      if (!_snapshotOpen) {
        return;
      }
      if (change.user != null) {
        _snapshotOpen = false;
      }
      add(AuthStateChanged(change, observedGeneration: _generation));
      return;
    }

    _snapshotOpen = false;
    add(
      AuthStateChanged(
        change,
        observedGeneration: _generation,
        callGeneration: _callGeneration(change),
      ),
    );
  }

  /// The SDK call that is emitting [change], or null for an external event.
  int? _callGeneration(AuthChange change) {
    return switch (change) {
      AuthChangeSignedIn() || AuthChangeUserUpdated() => _sessionCallGeneration,
      AuthChangeSignedOut() => _signOutCallGeneration,
      AuthChangeInitial() ||
      AuthChangeRecovery() ||
      AuthChangeRefreshed() => null,
    };
  }

  Future<void> _onSignIn(SignInRequested event, Emitter<AuthState> emit) async {
    final generation = ++_generation;
    _latestCommand = _CommandKind.signIn;
    _snapshotOpen = false;
    final userAtStart = _currentUserId();
    emit(const AuthLoading());
    final result = await _runSessionCall(
      generation,
      () => _signIn(email: event.email, password: event.password),
    );
    if (result == null || generation != _generation || isClosed) {
      return;
    }
    switch (result) {
      case Ok(:final value):
        emit(Authenticated(value));
      case Err(:final failure):
        await _failSignInOrSignUp(generation, userAtStart, failure, emit);
    }
  }

  Future<void> _onSignUp(SignUpRequested event, Emitter<AuthState> emit) async {
    final generation = ++_generation;
    _latestCommand = _CommandKind.signUp;
    _snapshotOpen = false;
    final userAtStart = _currentUserId();
    emit(const AuthLoading());
    final result = await _runSessionCall(
      generation,
      () => _signUp(email: event.email, password: event.password),
    );
    if (result == null || generation != _generation || isClosed) {
      return;
    }
    switch (result) {
      case Ok(value: SignUpSession(:final user)):
        emit(Authenticated(user));
      case Ok(value: SignUpConfirmationPending()):
        emit(const EmailConfirmationPending());
      case Err(:final failure):
        await _failSignInOrSignUp(generation, userAtStart, failure, emit);
    }
  }

  Future<void> _onSignOut(
    SignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    final generation = ++_generation;
    _latestCommand = _CommandKind.signOut;
    _snapshotOpen = false;
    await _runSignOutCall(generation, emit, emitUnauthenticated: true);
  }

  Future<void> _onUpdatePassword(
    UpdatePasswordRequested event,
    Emitter<AuthState> emit,
  ) async {
    final generation = ++_generation;
    _latestCommand = _CommandKind.updatePassword;
    _snapshotOpen = false;
    final current = state;
    if (current is PasswordRecovery && current.failure != null) {
      emit(PasswordRecovery(current.user));
    }
    final result = await _runSessionCall(
      generation,
      () => _updatePassword(password: event.password),
    );
    if (result == null || generation != _generation || isClosed) {
      return;
    }
    switch (result) {
      case Ok(:final value):
        emit(Authenticated(value));
      case Err(failure: AuthFailure()):
        emit(const Unauthenticated());
      case Err(:final failure):
        final recovery = state;
        if (recovery is PasswordRecovery) {
          emit(PasswordRecovery(recovery.user, failure: failure));
        } else {
          emit(AuthError(failure));
        }
    }
  }

  void _onBootstrapTimedOut(BootstrapTimedOut event, Emitter<AuthState> emit) {
    if (state is! AuthInitial) {
      return;
    }
    switch (_getCurrentUser()) {
      case Ok(value: final AppUser user):
        emit(Authenticated(user));
      case Ok():
      case Err():
        emit(const Unauthenticated());
    }
  }

  Future<void> _onAuthStateChanged(
    AuthStateChanged event,
    Emitter<AuthState> emit,
  ) async {
    final change = event.change;
    if (change is AuthChangeInitial) {
      _applyInitial(event, change, emit);
      return;
    }

    final callGeneration = event.callGeneration;
    if (callGeneration != null && callGeneration != _generation) {
      if (_latestCommand == _CommandKind.signOut && _hasSessionUser(change)) {
        await _clearResurrectedSession();
      }
      return;
    }

    switch (change) {
      case AuthChangeSignedOut():
        emit(const Unauthenticated());
      case AuthChangeRecovery(:final user):
        if (_latestCommand == _CommandKind.signOut) {
          return;
        }
        emit(PasswordRecovery(user));
      case AuthChangeSignedIn(:final user):
        _applySignedIn(user, emit);
      case AuthChangeRefreshed(:final user):
      case AuthChangeUserUpdated(:final user):
        _applySessionUpdate(user, emit);
      case AuthChangeInitial():
        break;
    }
  }

  void _applyInitial(
    AuthStateChanged event,
    AuthChangeInitial change,
    Emitter<AuthState> emit,
  ) {
    if (event.observedGeneration != _generation) {
      return;
    }
    final user = change.user;
    if (user == null) {
      if (!_snapshotOpen || state is! AuthInitial) {
        return;
      }
      emit(const Unauthenticated());
      return;
    }
    emit(Authenticated(user));
  }

  void _applySignedIn(AppUser user, Emitter<AuthState> emit) {
    if (_latestCommand == _CommandKind.signOut) {
      return;
    }
    if (state is PasswordRecovery) {
      return;
    }
    emit(Authenticated(user));
  }

  void _applySessionUpdate(AppUser user, Emitter<AuthState> emit) {
    if (_latestCommand == _CommandKind.signOut) {
      return;
    }
    final current = state;
    if (current is PasswordRecovery) {
      if (current.user != user) {
        emit(PasswordRecovery(user, failure: current.failure));
      }
      return;
    }
    if (current is Authenticated && current.user == user) {
      return;
    }
    emit(Authenticated(user));
  }

  Future<void> _failSignInOrSignUp(
    int generation,
    String? userAtStart,
    Failure failure,
    Emitter<AuthState> emit,
  ) async {
    if (generation != _generation || isClosed) {
      return;
    }
    final userNow = _currentUserId();
    if (userNow == userAtStart) {
      if (userAtStart != null) {
        final current = _getCurrentUser();
        if (current case Ok(value: final AppUser user)) {
          emit(Authenticated(user));
          return;
        }
      }
      emit(AuthError(failure));
      return;
    }
    if (generation != _generation) {
      return;
    }
    await _runSignOutCall(generation, emit, emitUnauthenticated: false);
    if (generation != _generation || isClosed) {
      return;
    }
    emit(AuthError(failure));
  }

  Future<void> _clearResurrectedSession() async {
    if (_latestCommand != _CommandKind.signOut) {
      return;
    }
    final generation = _generation;
    if (_currentUserId() == null || generation != _generation) {
      return;
    }
    await _runSignOutCall(generation, null, emitUnauthenticated: false);
  }

  Future<T?> _runSessionCall<T>(
    int generation,
    Future<T> Function() action,
  ) async {
    final pending = _sessionCall;
    if (pending != null) {
      await pending;
    }
    if (generation != _generation || isClosed) {
      return null;
    }
    final done = Completer<void>();
    _sessionCall = done.future;
    _sessionCallGeneration = generation;
    try {
      return await action();
    } finally {
      if (_sessionCallGeneration == generation) {
        _sessionCallGeneration = null;
      }
      if (!done.isCompleted) {
        done.complete();
      }
      if (identical(_sessionCall, done.future)) {
        _sessionCall = null;
      }
    }
  }

  Future<void> _runSignOutCall(
    int generation,
    Emitter<AuthState>? emit, {
    required bool emitUnauthenticated,
  }) async {
    final pending = _signOutCall;
    if (pending != null) {
      await pending;
    }
    if (generation != _generation || isClosed) {
      return;
    }
    final done = Completer<void>();
    _signOutCall = done.future;
    _signOutCallGeneration = generation;
    try {
      await _signOut();
      if (!emitUnauthenticated ||
          generation != _generation ||
          isClosed ||
          emit == null) {
        return;
      }
      emit(const Unauthenticated());
    } finally {
      if (_signOutCallGeneration == generation) {
        _signOutCallGeneration = null;
      }
      if (!done.isCompleted) {
        done.complete();
      }
      if (identical(_signOutCall, done.future)) {
        _signOutCall = null;
      }
    }
  }

  String? _currentUserId() {
    return switch (_getCurrentUser()) {
      Ok(value: final AppUser user) => user.id,
      Ok() || Err() => null,
    };
  }

  bool _hasSessionUser(AuthChange change) {
    return switch (change) {
      AuthChangeSignedIn() ||
      AuthChangeRecovery() ||
      AuthChangeRefreshed() ||
      AuthChangeUserUpdated() => true,
      AuthChangeInitial(:final user) => user != null,
      AuthChangeSignedOut() => false,
    };
  }
}

enum _CommandKind { signIn, signUp, updatePassword, signOut }
