import 'package:boson/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Profile reads and delivery writes through `profiles`.
///
/// [client] is the client created during bootstrap. RLS limits both calls
/// to the current user. This is the only place that selects or updates the
/// table.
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
    // RLS already limits the update to the current user. The select after
    // the write returns the stored row, including an unchanged full_name.
    return _client
        .from('profiles')
        .update({
          'phone': phone,
          'address_line': addressLine,
          'city': city,
          'area': area,
        })
        .select(_columns)
        .single();
  }
}
