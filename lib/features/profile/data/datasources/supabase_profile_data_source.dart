import 'package:boson/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Profile reads and writes through `profiles`.
///
/// [client] is the client created during bootstrap. RLS limits the calls
/// to the current user. Updates also filter by that user id, because
/// PostgREST requires a WHERE clause. This is the only place that selects
/// or updates the table.
final class SupabaseProfileDataSource implements ProfileRemoteDataSource {
  /// Creates a data source for [client].
  const SupabaseProfileDataSource(this._client);

  final SupabaseClient _client;

  static const _columns = 'id, full_name, phone, address_line, city, area';

  @override
  Future<Map<String, dynamic>?> fetchProfile() {
    return _client.from('profiles').select(_columns).maybeSingle();
  }

  @override
  Future<Map<String, dynamic>> updateDelivery({
    required String? phone,
    required String? addressLine,
    required String? city,
    required String? area,
  }) {
    // PostgREST rejects UPDATE without a WHERE clause, even when RLS would
    // already limit the write to the current user.
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const AuthException('Not authenticated');
    }
    return _client
        .from('profiles')
        .update({
          'phone': phone,
          'address_line': addressLine,
          'city': city,
          'area': area,
        })
        .eq('id', userId)
        .select(_columns)
        .single();
  }

  @override
  Future<Map<String, dynamic>> updateProfile({
    required String? fullName,
    required String? phone,
    required String? addressLine,
    required String? city,
    required String? area,
  }) {
    // PostgREST rejects UPDATE without a WHERE clause, even when RLS would
    // already limit the write to the current user.
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const AuthException('Not authenticated');
    }
    return _client
        .from('profiles')
        .update({
          'full_name': fullName,
          'phone': phone,
          'address_line': addressLine,
          'city': city,
          'area': area,
        })
        .eq('id', userId)
        .select(_columns)
        .single();
  }
}
