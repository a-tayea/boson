import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/auth/presentation/auth_failure_text.dart';
import 'package:boson/features/auth/presentation/auth_form_validation.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/auth/presentation/widgets/auth_fields.dart';
import 'package:boson/features/auth/presentation/widgets/auth_form_chrome.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Sets a new password on the recovery session.
///
/// System Back and the header Back both pop, which runs the route `onExit`
/// and signs out. Success is a normal session, and the router opens Home.
/// There is no "you can now sign in" panel.
class NewPasswordPage extends StatefulWidget {
  /// Creates the new-password screen.
  const NewPasswordPage({super.key});

  @override
  State<NewPasswordPage> createState() => _NewPasswordPageState();
}

class _NewPasswordPageState extends State<NewPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  var _obscurePassword = true;
  var _obscureConfirm = true;

  /// The update command does not emit a loading session state, so the spinner
  /// lives here until the recovery state settles or the route is left.
  var _submitting = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }
    setState(() => _submitting = true);
    context.read<AuthBloc>().add(
      UpdatePasswordRequested(password: _password.text),
    );
  }

  void _onState(AuthState state) {
    if (!_submitting || !mounted) {
      return;
    }
    final settled = switch (state) {
      PasswordRecovery(:final failure) => failure != null,
      Unauthenticated() || Authenticated() || AuthError() => true,
      _ => false,
    };
    if (settled) {
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) {
        if (didPop) {
          return;
        }
        Navigator.of(context).pop();
      },
      child: BlocConsumer<AuthBloc, AuthState>(
        listener: (context, state) => _onState(state),
        builder: (context, state) {
          final failure = state is PasswordRecovery ? state.failure : null;
          final shown = _submitting ? null : failure;
          return AuthPageBody(
            header: AuthScreenHeader(
              backLabel: l10n.back,
              title: l10n.newPassword,
              onBack: () => Navigator.of(context).pop(),
            ),
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.chooseNewPassword,
                  style: type.headlineMd.copyWith(color: scheme.onSurface),
                ),
              ),
              const SizedBox(height: BosonSpacing.xs),
              Text(
                l10n.newPasswordBody,
                style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: BosonSpacing.xl),
              AuthFormCard(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AuthPasswordField(
                        controller: _password,
                        enabled: !_submitting,
                        label: l10n.newPassword,
                        hint: l10n.newPasswordHint,
                        obscured: _obscurePassword,
                        showLabel: l10n.showPassword,
                        hideLabel: l10n.hidePassword,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newPassword],
                        onToggle: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                        validator: (value) {
                          if (newPasswordIssue(value ?? '') == null) {
                            return null;
                          }
                          return l10n.passwordTooShort;
                        },
                      ),
                      const SizedBox(height: BosonSpacing.lg),
                      AuthPasswordField(
                        controller: _confirm,
                        enabled: !_submitting,
                        label: l10n.confirmPassword,
                        hint: l10n.confirmNewPasswordHint,
                        obscured: _obscureConfirm,
                        showLabel: l10n.showPassword,
                        hideLabel: l10n.hidePassword,
                        autofillHints: const [AutofillHints.newPassword],
                        onSubmitted: (_) => _submit(),
                        onToggle: () {
                          setState(() => _obscureConfirm = !_obscureConfirm);
                        },
                        validator: (value) {
                          if (authPasswordsMatch(
                            password: _password.text,
                            confirm: value ?? '',
                          )) {
                            return null;
                          }
                          return l10n.passwordsDoNotMatch;
                        },
                      ),
                      if (shown != null) ...[
                        const SizedBox(height: BosonSpacing.lg),
                        AuthErrorBanner(
                          message: newPasswordFailureText(l10n, shown),
                          onRetry: newPasswordFailureCanRetry(shown)
                              ? _submit
                              : null,
                        ),
                      ],
                      const SizedBox(height: BosonSpacing.lg),
                      AuthSubmitButton(
                        label: l10n.updatePassword,
                        loadingLabel: l10n.updatingPassword,
                        isLoading: _submitting,
                        onPressed: _submit,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
