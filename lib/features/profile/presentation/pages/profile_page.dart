import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:boson/features/profile/presentation/profile_cubit.dart';
import 'package:boson/features/profile/presentation/profile_display.dart';
import 'package:boson/features/profile/presentation/profile_state.dart';
import 'package:boson/features/profile/presentation/widgets/profile_skeleton.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Signed-in Profile tab. Reads the app-level [ProfileCubit] and [AuthBloc].
///
/// Home is opened while the session is still held, so the guard does not
/// send the signed-out user to the login wall.
class ProfilePage extends StatelessWidget {
  /// Creates the profile tab.
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                BosonSpacing.pageMargin,
                BosonSpacing.lg,
                BosonSpacing.pageMargin,
                BosonSpacing.md,
              ),
              child: Text(
                l10n.tabProfile,
                style: type.headlineSm.copyWith(color: scheme.onSurface),
              ),
            ),
            Expanded(
              child: BlocBuilder<AuthBloc, AuthState>(
                builder: (context, authState) {
                  final email = authState is Authenticated
                      ? authState.user.email
                      : '';
                  return BlocBuilder<ProfileCubit, ProfileState>(
                    builder: (context, state) {
                      return _ProfileBody(state: state, email: email);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({required this.state, required this.email});

  final ProfileState state;
  final String email;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final profile = _keptProfile(state);
    if (profile != null) {
      return _LoadedProfile(profile: profile, email: email);
    }
    final loadFailed = switch (state) {
      ProfileLoadFailure() => true,
      ProfileSaveFailure(:final profile) => profile == null,
      _ => false,
    };
    if (loadFailed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: CatalogFeedback(
              title: l10n.profileCouldNotLoad,
              icon: Icons.error_outline,
              actionLabel: l10n.retry,
              onAction: () => context.read<ProfileCubit>().load(),
            ),
          ),
          const _SignOutBar(),
        ],
      );
    }
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: ProfileSkeleton()),
        _SignOutBar(),
      ],
    );
  }
}

class _LoadedProfile extends StatelessWidget {
  const _LoadedProfile({required this.profile, required this.email});

  final Profile profile;
  final String email;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        BosonSpacing.pageMargin,
        BosonSpacing.lg,
        BosonSpacing.pageMargin,
        BosonSpacing.xl,
      ),
      children: [
        _IdentityCard(profile: profile, email: email),
        const SizedBox(height: BosonSpacing.lg),
        _AddressCard(profile: profile),
        const SizedBox(height: BosonSpacing.lg),
        const _ActionsCard(),
        const SizedBox(height: BosonSpacing.lg),
        const _SignOutButton(),
      ],
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.profile, required this.email});

  final Profile profile;
  final String email;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    final name = profile.fullName?.trim();
    final hasName = name != null && name.isNotEmpty;
    final phone = profile.phone?.trim();
    final hasPhone = phone != null && phone.isNotEmpty;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.lg),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(
                dimension: 56,
                child: Center(
                  child: Text(
                    profileInitials(fullName: profile.fullName, email: email),
                    style: type.titleLg.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: BosonSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasName ? name : l10n.profileNameEmpty,
                    style: type.titleMd.copyWith(
                      color: hasName
                          ? scheme.onSurface
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    email,
                    style: type.bodySm.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: BosonSpacing.xs),
                  Text(
                    hasPhone ? phone : l10n.profilePhoneEmpty,
                    style: type.monoSm.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    final line = profileAddressLine(
      addressLine: profile.addressLine,
      city: profile.city,
    );
    final area = profile.area?.trim();
    final hasArea = area != null && area.isNotEmpty;
    final isEmpty = line == null && !hasArea;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.savedDeliveryAddress,
              style: type.titleSm.copyWith(color: scheme.onSurface),
            ),
            const SizedBox(height: BosonSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    top: BosonSpacing.xs,
                  ),
                  child: Icon(
                    Icons.location_on,
                    size: 20,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: BosonSpacing.sm),
                Expanded(
                  child: isEmpty
                      ? Text(
                          l10n.profileAddressEmpty,
                          style: type.bodyMd.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (line != null)
                              Text(
                                line,
                                style: type.bodyMd.copyWith(
                                  color: scheme.onSurface,
                                ),
                              ),
                            if (hasArea)
                              Text(
                                l10n.profileAreaLabel(area),
                                style: type.bodySm.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionsCard extends StatelessWidget {
  const _ActionsCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _ActionRow(
            icon: Icons.favorite_border,
            title: l10n.wishlist,
            subtitle: l10n.wishlistComingLater,
            enabled: false,
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          _ActionRow(
            icon: Icons.person_outline,
            title: l10n.editProfile,
            subtitle: l10n.editProfileSubtitle,
            onTap: () => context.push('/profile/edit'),
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: BosonSpacing.touchTarget),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: BosonSpacing.lg,
          vertical: BosonSpacing.md,
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: scheme.primary),
            const SizedBox(width: BosonSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: type.titleSm.copyWith(color: scheme.onSurface),
                  ),
                  Text(
                    subtitle,
                    style: type.bodySm.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 20, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
    if (!enabled) {
      return Semantics(
        container: true,
        button: true,
        enabled: false,
        label: '$title. $subtitle',
        child: ExcludeSemantics(child: Opacity(opacity: 0.4, child: row)),
      );
    }
    return Semantics(
      container: true,
      button: true,
      label: '$title. $subtitle',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: ExcludeSemantics(child: row),
        ),
      ),
    );
  }
}

class _SignOutBar extends StatelessWidget {
  const _SignOutBar();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        BosonSpacing.pageMargin,
        BosonSpacing.md,
        BosonSpacing.pageMargin,
        BosonSpacing.lg,
      ),
      child: _SignOutButton(),
    );
  }
}

class _SignOutButton extends StatelessWidget {
  const _SignOutButton();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.error,
          side: BorderSide(color: scheme.outline),
        ),
        onPressed: () {
          context.go('/');
          context.read<AuthBloc>().add(const SignOutRequested());
        },
        icon: const Icon(Icons.logout, size: 20),
        label: Text(l10n.signOut),
      ),
    );
  }
}

Profile? _keptProfile(ProfileState state) {
  return switch (state) {
    ProfileLoaded(:final profile) => profile,
    ProfileSaving(:final profile) => profile,
    ProfileSaveFailure(:final profile) => profile,
    _ => null,
  };
}
