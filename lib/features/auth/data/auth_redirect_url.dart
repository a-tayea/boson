/// Recovery and confirmation callback allow-listed in local Auth config.
///
/// Signup and password reset pass this URL. Without it, GoTrue uses
/// `site_url`. The Android intent filter for this scheme comes later.
const authRedirectUrl = 'io.github.atayea.boson://login-callback';
