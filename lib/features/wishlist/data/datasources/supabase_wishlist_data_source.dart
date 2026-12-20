import 'package:boson/features/wishlist/data/datasources/wishlist_remote_data_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Wishlist reads and writes through `wishlist_items`.
///
/// [client] is the client created during bootstrap. RLS limits the calls
/// to the current user. This is the only place that selects, inserts, or
/// deletes the table.
final class SupabaseWishlistDataSource implements WishlistRemoteDataSource {
  /// Creates a data source for [client].
  const SupabaseWishlistDataSource(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> fetchProductIds() {
    // Missing session must be AuthFailure, not a later grant error from an
    // anonymous select.
    _requireUserId();
    return _client
        .from('wishlist_items')
        .select('product_id')
        .order('created_at', ascending: false);
  }

  @override
  Future<void> insertItem({required String productId}) {
    // Insert sends the session user id. RLS still enforces own rows and
    // active products. Do not upsert: the table has no UPDATE policy.
    final userId = _requireUserId();
    return _client.from('wishlist_items').insert({
      'user_id': userId,
      'product_id': productId,
    });
  }

  @override
  Future<void> deleteItem({required String productId}) {
    _requireUserId();
    // PostgREST rejects DELETE without a WHERE clause, even when RLS would
    // already limit the write to the current user.
    return _client.from('wishlist_items').delete().eq('product_id', productId);
  }

  String _requireUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const AuthException('Not authenticated');
    }
    return userId;
  }
}
