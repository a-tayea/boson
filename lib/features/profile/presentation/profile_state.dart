import 'package:boson/core/error/failure.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:equatable/equatable.dart';

/// What the app-level profile cubit can show.
sealed class ProfileState extends Equatable {
  const ProfileState();

  @override
  List<Object?> get props => const [];
}

/// No successful load in this session.
final class ProfileInitial extends ProfileState {
  /// Creates the signed-out state.
  const ProfileInitial();
}

/// The first `GetProfile` for this auth entry is in flight.
final class ProfileLoading extends ProfileState {
  /// Creates the loading state.
  const ProfileLoading();
}

/// The profile loaded for this session.
final class ProfileLoaded extends ProfileState {
  /// Creates a loaded state for [profile].
  const ProfileLoaded(this.profile);

  /// Last successful server profile.
  final Profile profile;

  @override
  List<Object?> get props => [profile];
}

/// The first `GetProfile` failed.
final class ProfileLoadFailure extends ProfileState {
  /// Creates a load failure for [failure].
  const ProfileLoadFailure(this.failure);

  /// Typed failure from `GetProfile`.
  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// A delivery save is in flight.
///
/// [profile] is the last successful profile, or null when none has loaded.
final class ProfileSaving extends ProfileState {
  /// Creates a saving state that keeps [profile].
  const ProfileSaving(this.profile);

  /// Last successful profile, if any.
  final Profile? profile;

  @override
  List<Object?> get props => [profile];
}

/// The latest delivery save failed.
///
/// [profile] is the last successful profile, or null when none has loaded.
final class ProfileSaveFailure extends ProfileState {
  /// Creates a save failure that keeps [profile] and [failure].
  const ProfileSaveFailure({required this.profile, required this.failure});

  /// Last successful profile, if any.
  final Profile? profile;

  /// Typed failure from validation or `UpdateProfile`.
  final Failure failure;

  @override
  List<Object?> get props => [profile, failure];
}
