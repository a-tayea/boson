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
import 'package:go_router/go_router.dart';

/// Email and password sign-in.
///
/// A successful session is moved by the router. This page does not navigate
/// to Home itself.
class LoginPage extends StatefulWidget {
  /// Creates the login screen.
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  var _obscurePassword = true;
  var _submitted = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }
    setState(() => _submitted = true);
    context.read<AuthBloc>().add(
      SignInRequested(email: _email.text.trim(), password: _password.text),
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
            backLabel: l10n.backToHome,
            onBack: () => context.go('/'),
            middle: _Wordmark(label: l10n.appTitle),
          ),
          footer: _AlternateAccount(
            prompt: l10n.newToBoson,
            action: l10n.createAccount,
            onPressed: isLoading
                ? null
                : () => openAuthRoute(context, '/register'),
          ),
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.signIn,
                style: type.headlineLg.copyWith(color: scheme.onSurface),
              ),
            ),
            const SizedBox(height: BosonSpacing.xs),
            Text(
              l10n.signInSubtitle,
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
                      hint: l10n.passwordHint,
                      obscured: _obscurePassword,
                      showLabel: l10n.showPassword,
                      hideLabel: l10n.hidePassword,
                      onToggle: () {
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                      onSubmitted: (_) => _submit(),
                      labelTrailing: TextButton(
                        onPressed: isLoading
                            ? null
                            : () => openAuthRoute(context, '/reset'),
                        style: TextButton.styleFrom(
                          foregroundColor: scheme.secondary,
                          textStyle: type.labelSm,
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: BosonSpacing.sm,
                          ),
                        ),
                        child: Text(l10n.forgotPassword),
                      ),
                      validator: (value) {
                        if (loginPasswordIssue(value ?? '') == null) {
                          return null;
                        }
                        return l10n.passwordRequired;
                      },
                    ),
                    if (shown != null) ...[
                      const SizedBox(height: BosonSpacing.lg),
                      AuthErrorBanner(
                        message: authFailureText(
                          l10n,
                          shown,
                          kind: AuthSubmitKind.signIn,
                        ),
                        onRetry: authFailureCanRetry(shown) ? _submit : null,
                      ),
                    ],
                    const SizedBox(height: BosonSpacing.lg),
                    AuthSubmitButton(
                      label: l10n.signIn,
                      loadingLabel: l10n.signingIn,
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

class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    final size = type.titleMd.fontSize ?? 16;
    return Text(
      label,
      textAlign: TextAlign.center,
      style: type.titleMd.copyWith(
        fontFamily: BosonFonts.display,
        letterSpacing: size * 0.06,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}

class _AlternateAccount extends StatelessWidget {
  const _AlternateAccount({
    required this.prompt,
    required this.action,
    required this.onPressed,
  });

  final String prompt;
  final String action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          prompt,
          style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
        ),
        TextButton(onPressed: onPressed, child: Text(action)),
      ],
    );
  }
}
