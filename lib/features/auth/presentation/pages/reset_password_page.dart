import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/widgets/boson_glyph.dart';
import 'package:boson/core/widgets/boson_orbit.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/auth_failure_text.dart';
import 'package:boson/features/auth/presentation/auth_form_validation.dart';
import 'package:boson/features/auth/presentation/auth_route.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/password_reset_cubit.dart';
import 'package:boson/features/auth/presentation/password_reset_state.dart';
import 'package:boson/features/auth/presentation/widgets/auth_fields.dart';
import 'package:boson/features/auth/presentation/widgets/auth_form_chrome.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Asks for a reset email. The new password arrives through the deep link.
class ResetPasswordPage extends StatelessWidget {
  /// Creates the reset screen and its cubit.
  const ResetPasswordPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final authBloc = context.read<AuthBloc>();
        return PasswordResetCubit(
          ResetPassword(context.read<AuthRepository>()),
          onAccepted: (attempt) => authBloc.add(RecoveryLinkExpected(attempt)),
        );
      },
      child: const _ResetPasswordView(),
    );
  }
}

class _ResetPasswordView extends StatefulWidget {
  const _ResetPasswordView();

  @override
  State<_ResetPasswordView> createState() => _ResetPasswordViewState();
}

class _ResetPasswordViewState extends State<_ResetPasswordView> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _submit() {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }
    context.read<PasswordResetCubit>().submit(_email.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<PasswordResetCubit, PasswordResetState>(
      builder: (context, state) {
        final isSending = state is PasswordResetSubmitting;
        return AuthPageBody(
          header: AuthScreenHeader(
            backLabel: l10n.backToSignIn,
            title: l10n.resetPassword,
            onBack: () => openAuthRoute(context, '/login'),
          ),
          children: [
            AuthHeading(
              title: l10n.forgotPasswordHeading,
              subtitle: l10n.resetPasswordBody,
            ),
            if (state is PasswordResetSent)
              const _ResetSentCard()
            else
              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AuthEmailField(
                      controller: _email,
                      enabled: !isSending,
                      label: l10n.emailAddress,
                      hint: l10n.emailHint,
                      textInputAction: TextInputAction.done,
                      validator: (value) {
                        if (isAcceptableAuthEmail(value ?? '')) {
                          return null;
                        }
                        return l10n.invalidEmail;
                      },
                    ),
                    if (state case PasswordResetFailure(:final failure)) ...[
                      const SizedBox(height: BosonSpacing.pageMargin),
                      AuthErrorBanner(
                        message: authFailureText(
                          l10n,
                          failure,
                          kind: AuthSubmitKind.resetPassword,
                        ),
                        onRetry: authFailureCanRetry(failure) ? _submit : null,
                      ),
                    ],
                    const SizedBox(height: BosonSpacing.pageMargin),
                    AuthSubmitButton(
                      label: l10n.sendResetLink,
                      loadingLabel: l10n.sendingResetLink,
                      isLoading: isSending,
                      onPressed: _submit,
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ResetSentCard extends StatelessWidget {
  const _ResetSentCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(BosonRadii.stage),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(22, 24, 22, 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const BosonOrbit(
              size: 84,
              angle: -45,
              child: BosonGlyph(BosonGlyphs.mail, size: 30),
            ),
            const SizedBox(height: BosonSpacing.pageMargin),
            Text(
              l10n.resetLinkRequested,
              style: type.headlineSm.copyWith(color: scheme.onSurface),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.resetLinkSentBody,
              style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
