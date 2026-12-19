import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/failure_mapper.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:boson/features/profile/data/models/profile_rows.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:boson/features/profile/domain/repositories/profile_repository.dart';

/// Maps profile rows and PostgREST errors into [Result].
final class SupabaseProfileRepository implements ProfileRepository {
  /// [dataSource] performs the queries. Parsers run in this class so a bad
  /// row becomes [UnexpectedFailure] at the repository boundary.
  const SupabaseProfileRepository(this._dataSource);

  final ProfileRemoteDataSource _dataSource;

  @override
  Future<Result<Profile>> getProfile() {
    return _run(() async {
      final row = await _dataSource.fetchProfile();
      if (row == null) {
        return const Err(NotFoundFailure());
      }
      return Ok(parseProfile(row));
    });
  }

  @override
  Future<Result<Profile>> updateDelivery({
    required String? phone,
    required String? addressLine,
    required String? city,
    required String? area,
  }) {
    return _run(() async {
      final row = await _dataSource.updateDelivery(
        phone: phone,
        addressLine: addressLine,
        city: city,
        area: _blankToNull(area),
      );
      return Ok(parseProfile(row));
    });
  }

  @override
  Future<Result<Profile>> updateProfile({
    required String? fullName,
    required String? phone,
    required String? addressLine,
    required String? city,
    required String? area,
  }) {
    return _run(() async {
      final row = await _dataSource.updateProfile(
        fullName: _blankToNull(fullName),
        phone: phone,
        addressLine: addressLine,
        city: city,
        area: _blankToNull(area),
      );
      return Ok(parseProfile(row));
    });
  }

  Future<Result<T>> _run<T>(Future<Result<T>> Function() action) async {
    try {
      return await action();
    } on Object catch (error) {
      // Programming errors propagate. SDK and transport errors become
      // a Failure. [FormatException] from a parser is [UnexpectedFailure].
      return Err(mapException(error));
    }
  }
}

String? _blankToNull(String? value) {
  if (value == null) {
    return null;
  }
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  return trimmed;
}
