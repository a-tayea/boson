/// Recovery and confirmation callback allow-listed in local Auth config.
///
/// Signup and password reset pass this URL. Without it, GoTrue uses
/// `site_url`. The Android intent filter matches this scheme and host.
/// supabase_flutter exchanges the code. This app does not.
const authRedirectUrl = 'io.github.atayea.boson://login-callback';
