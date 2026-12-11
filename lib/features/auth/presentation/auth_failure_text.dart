import 'package:boson/core/error/failure.dart';
import 'package:boson/l10n/app_localizations.dart';

/// Which form produced [Failure], so the auth message can name that action.
enum AuthSubmitKind { signIn, signUp, resetPassword }

/// User-facing copy for a failed auth command.
///
/// [AuthFailure] has no server message. Other failures share one retryable
/// sentence, because the form cannot tell a timeout from a server error.
String authFailureText(
  AppLocalizations l10n,
  Failure failure, {
  required AuthSubmitKind kind,
}) {
  if (failure is AuthFailure) {
    return switch (kind) {
      AuthSubmitKind.signIn => l10n.incorrectCredentials,
      AuthSubmitKind.signUp => l10n.couldNotCreateAccount,
      AuthSubmitKind.resetPassword => l10n.couldNotSendResetLink,
    };
  }
  return l10n.authRequestFailed;
}

/// Auth rejection is corrected by editing the form. Transport failures retry.
bool authFailureCanRetry(Failure failure) => failure is! AuthFailure;

/// Copy for a password update that left the recovery session in place.
///
/// A rejected password is one sentence. The form cannot tell a reused
/// password from a weak one, because both arrive as [ValidationFailure].
/// Transport failures share one retryable sentence.
String newPasswordFailureText(AppLocalizations l10n, Failure failure) {
  if (failure is ValidationFailure) {
    return l10n.passwordNotAccepted;
  }
  return l10n.authRequestFailed;
}

/// A rejected password is fixed by editing it. Transport failures retry.
bool newPasswordFailureCanRetry(Failure failure) =>
    failure is! ValidationFailure;
