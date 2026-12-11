/// The signed-in identity the rest of the app is allowed to see.
///
/// Profile fields belong to the profile feature. Auth only carries the id
/// and the email from the session.
final class AppUser {
  /// Creates an identity. [id] and [email] come from the auth session.
  const AppUser({required this.id, required this.email});

  /// Auth user id. Matches `profiles.id` after the signup trigger.
  final String id;

  /// Email address on the auth user.
  final String email;

  @override
  bool operator ==(Object other) {
    return other is AppUser && other.id == id && other.email == email;
  }

  @override
  int get hashCode => Object.hash(id, email);
}
