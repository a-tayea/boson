import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_status_colors.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/auth_failure_text.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/auth_form_validation.dart';
import 'package:boson/features/auth/presentation/auth_route.dart';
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
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;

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
            Semantics(
              header: true,
              child: Text(
                l10n.forgotPasswordHeading,
                style: type.headlineMd.copyWith(color: scheme.onSurface),
              ),
            ),
            const SizedBox(height: BosonSpacing.xs),
            Text(
              l10n.resetPasswordBody,
              style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: BosonSpacing.xl),
            if (state is PasswordResetSent)
              const _ResetSentCard()
            else
              AuthFormCard(
                child: Form(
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
                        const SizedBox(height: BosonSpacing.lg),
                        AuthErrorBanner(
                          message: authFailureText(
                            l10n,
                            failure,
                            kind: AuthSubmitKind.resetPassword,
                          ),
                          onRetry: authFailureCanRetry(failure)
                              ? _submit
                              : null,
                        ),
                      ],
                      const SizedBox(height: BosonSpacing.lg),
                      AuthSubmitButton(
                        label: l10n.sendResetLink,
                        loadingLabel: l10n.sendingResetLink,
                        isLoading: isSending,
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

class _ResetSentCard extends StatelessWidget {
  const _ResetSentCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    final status = BosonStatusColors.of(context);
    return AuthFormCard(
      child: Column(
        children: [
          ExcludeSemantics(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: status.successContainer,
                shape: BoxShape.circle,
              ),
              child: SizedBox(
                width: 56,
                height: 56,
                child: Icon(
                  Icons.mark_email_read_outlined,
                  size: 28,
                  color: status.success,
                ),
              ),
            ),
          ),
          const SizedBox(height: BosonSpacing.md),
          Text(
            l10n.resetLinkRequested,
            textAlign: TextAlign.center,
            style: type.titleMd.copyWith(color: scheme.onSurface),
          ),
          const SizedBox(height: BosonSpacing.xs),
          Text(
            l10n.resetLinkSentBody,
            textAlign: TextAlign.center,
            style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
