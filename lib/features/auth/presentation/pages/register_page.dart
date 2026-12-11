import 'package:boson/core/error/failure.dart';
import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/auth/presentation/auth_failure_text.dart';
import 'package:boson/features/auth/presentation/auth_form_validation.dart';
import 'package:boson/features/auth/presentation/auth_route.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/auth/presentation/widgets/auth_fields.dart';
import 'package:boson/features/auth/presentation/widgets/auth_form_chrome.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Registration. Confirmation-off signup becomes a session in the bloc.
///
/// This page does not choose Home or the confirmation screen. The router does.
class RegisterPage extends StatefulWidget {
  /// Creates the registration screen.
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  var _obscurePassword = true;
  var _obscureConfirm = true;
  var _submitted = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }
    setState(() => _submitted = true);
    context.read<AuthBloc>().add(
      SignUpRequested(email: _email.text.trim(), password: _password.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;

    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final isLoading = _submitted && state is AuthLoading;
        Failure? failure;
        if (_submitted && state is AuthError) {
          failure = state.failure;
        }
        final shown = failure;
        return AuthPageBody(
          header: AuthScreenHeader(
            backLabel: l10n.backToSignIn,
            title: l10n.createAccount,
            onBack: isLoading ? null : () => openAuthRoute(context, '/login'),
          ),
          footer: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l10n.alreadyHaveAccount,
                style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
              ),
              TextButton(
                onPressed: isLoading
                    ? null
                    : () => openAuthRoute(context, '/login'),
                child: Text(l10n.signIn),
              ),
            ],
          ),
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.joinBoson,
                style: type.headlineMd.copyWith(color: scheme.onSurface),
              ),
            ),
            const SizedBox(height: BosonSpacing.xs),
            Text(
              l10n.registerSubtitle,
              style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: BosonSpacing.xl),
            AuthFormCard(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AuthEmailField(
                      controller: _email,
                      enabled: !isLoading,
                      label: l10n.emailAddress,
                      hint: l10n.emailHint,
                      validator: (value) {
                        if (isAcceptableAuthEmail(value ?? '')) {
                          return null;
                        }
                        return l10n.invalidEmail;
                      },
                    ),
                    const SizedBox(height: BosonSpacing.lg),
                    AuthPasswordField(
                      controller: _password,
                      enabled: !isLoading,
                      label: l10n.password,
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
                      enabled: !isLoading,
                      label: l10n.confirmPassword,
                      hint: l10n.confirmPasswordHint,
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
                        message: authFailureText(
                          l10n,
                          shown,
                          kind: AuthSubmitKind.signUp,
                        ),
                        onRetry: authFailureCanRetry(shown) ? _submit : null,
                      ),
                    ],
                    const SizedBox(height: BosonSpacing.lg),
                    AuthSubmitButton(
                      label: l10n.createAccount,
                      loadingLabel: l10n.creatingAccount,
                      isLoading: isLoading,
                      onPressed: _submit,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
