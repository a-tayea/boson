import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/profile/domain/egyptian_phone.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:boson/features/profile/domain/use_cases/profile_use_cases.dart';
import 'package:boson/features/profile/presentation/profile_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// App-level profile for the signed-in session.
///
/// Auth loads it. Sign-out resets it. [saveDelivery] returns a [Result] so
/// checkout can await the write without racing a listener. One epoch covers
/// both [load] and [saveDelivery]: [reset] bumps it so a late response
/// cannot restore the previous user's profile.
final class ProfileCubit extends Cubit<ProfileState> {
  /// Starts at [ProfileInitial]. Auth dispatches the load.
  ProfileCubit({
    required GetProfile getProfile,
    required UpdateProfile updateProfile,
  }) : super(const ProfileInitial()) {
    _getProfile = getProfile;
    _updateProfile = updateProfile;
  }

  late final GetProfile _getProfile;
  late final UpdateProfile _updateProfile;

  /// Bumped on reset so a late load or save is dropped.
  var _epoch = 0;

  var _loadInFlight = false;
  Future<Result<Profile>>? _saveInFlight;
  Profile? _profile;

  /// Loads the signed-in profile. A second call while one is running returns.
  Future<void> load() async {
    if (_loadInFlight) {
      return;
    }
    _loadInFlight = true;
    final epoch = _epoch;
    emit(const ProfileLoading());
    try {
      final result = await _getProfile();
      if (_stale(epoch)) {
        return;
      }
      switch (result) {
        case Ok(:final value):
          _profile = value;
          emit(ProfileLoaded(value));
        case Err(:final failure):
          emit(ProfileLoadFailure(failure));
      }
    } finally {
      if (epoch == _epoch) {
        _loadInFlight = false;
      }
    }
  }

  /// Saves checkout delivery fields and returns the stored profile.
  ///
  /// A second call while one is running returns that in-flight result.
  /// Invalid checkout fields return [ValidationFailure] and do not write.
  /// A save that finishes after [reset] returns [AuthFailure] and does not
  /// emit.
  Future<Result<Profile>> saveDelivery({
    required String phone,
    required String addressLine,
    required String city,
    String? area,
  }) {
    final inFlight = _saveInFlight;
    if (inFlight != null) {
      return inFlight;
    }
    final future = _saveDelivery(
      phone: phone,
      addressLine: addressLine,
      city: city,
      area: area,
    );
    _saveInFlight = future;
    return future.whenComplete(() {
      if (identical(_saveInFlight, future)) {
        _saveInFlight = null;
      }
    });
  }

  /// Clears the profile after sign-out and drops in-flight work.
  void reset() {
    _epoch++;
    _loadInFlight = false;
    _saveInFlight = null;
    _profile = null;
    emit(const ProfileInitial());
  }

  Future<Result<Profile>> _saveDelivery({
    required String phone,
    required String addressLine,
    required String city,
    required String? area,
  }) async {
    final epoch = _epoch;
    final invalid = _checkoutFailure(
      phone: phone,
      addressLine: addressLine,
      city: city,
      area: area,
    );
    if (invalid != null) {
      return Err(invalid);
    }
    emit(ProfileSaving(_profile));
    final result = await _updateProfile(
      phone: phone,
      addressLine: addressLine,
      city: city,
      area: area,
    );
    if (_stale(epoch)) {
      return const Err(AuthFailure());
    }
    switch (result) {
      case Ok(:final value):
        _profile = value;
        emit(ProfileLoaded(value));
        return Ok(value);
      case Err(:final failure):
        emit(ProfileSaveFailure(profile: _profile, failure: failure));
        return Err(failure);
    }
  }

  Failure? _checkoutFailure({
    required String phone,
    required String addressLine,
    required String city,
    required String? area,
  }) {
    if (normalizeEgyptianPhone(phone) is! CanonicalEgyptianPhone) {
      return const ValidationFailure();
    }
    if (addressLine.trim().isEmpty ||
        addressLine.trim().length > UpdateProfile.addressLineMaxLength) {
      return const ValidationFailure();
    }
    if (city.trim().isEmpty ||
        city.trim().length > UpdateProfile.cityMaxLength) {
      return const ValidationFailure();
    }
    final trimmedArea = area?.trim() ?? '';
    if (trimmedArea.length > UpdateProfile.areaMaxLength) {
      return const ValidationFailure();
    }
    return null;
  }

  bool _stale(int epoch) => epoch != _epoch || isClosed;
}
