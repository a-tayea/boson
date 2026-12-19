import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:boson/features/profile/domain/use_cases/profile_use_cases.dart';
import 'package:boson/features/profile/presentation/edit_profile_validation.dart';
import 'package:boson/features/profile/presentation/profile_cubit.dart';
import 'package:boson/features/profile/presentation/profile_state.dart';
import 'package:boson/features/profile/presentation/widgets/edit_profile_skeleton.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Root Edit Profile route. Reads the app-level [ProfileCubit].
///
/// A partial save is allowed. Checkout, not this screen, requires phone,
/// address line, and city.
class EditProfilePage extends StatefulWidget {
  /// Creates the edit-profile screen.
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _area = TextEditingController();

  var _prefilled = false;
  var _showFieldErrors = false;
  var _submitLock = false;
  Failure? _saveFailure;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final profile = _keptProfile(context.read<ProfileCubit>().state);
    if (profile != null) {
      _prefill(profile);
    }
  }

  @override
  void dispose() {
    _fullName.dispose();
    _phone.dispose();
    _address.dispose();
    _city.dispose();
    _area.dispose();
    super.dispose();
  }

  void _prefill(Profile profile) {
    if (_prefilled) {
      return;
    }
    _prefilled = true;
    _fullName.text = profile.fullName ?? '';
    _phone.text = profile.phone ?? '';
    _address.text = profile.addressLine ?? '';
    _city.text = profile.city ?? '';
    _area.text = profile.area ?? '';
  }

  void _onProfile(BuildContext context, ProfileState state) {
    final profile = _keptProfile(state);
    if (profile != null) {
      _prefill(profile);
    }
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/profile');
    }
  }

  Future<void> _save() async {
    if (_submitLock) {
      return;
    }
    setState(() => _submitLock = true);
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      setState(() {
        _showFieldErrors = true;
        _submitLock = false;
        _saveFailure = null;
      });
      return;
    }
    setState(() => _saveFailure = null);
    final result = await context.read<ProfileCubit>().saveProfile(
      fullName: _fullName.text,
      phone: _phone.text,
      addressLine: _address.text,
      city: _city.text,
      area: _area.text,
    );
    if (!mounted) {
      return;
    }
    switch (result) {
      case Ok():
        setState(() => _submitLock = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).profileUpdated)),
        );
        _leave();
      case Err(:final failure):
        setState(() {
          _submitLock = false;
          if (failure is ValidationFailure) {
            _showFieldErrors = true;
            _saveFailure = null;
          } else {
            _saveFailure = failure;
          }
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ProfileCubit, ProfileState>(
      listener: _onProfile,
      child: BlocBuilder<ProfileCubit, ProfileState>(
        builder: (context, state) {
          final saving = _submitLock || state is ProfileSaving;
          return PopScope(
            canPop: !saving,
            child: Scaffold(
              body: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _EditProfileHeader(canLeave: !saving, onLeave: _leave),
                    Expanded(
                      child: _EditProfileBody(
                        state: state,
                        formKey: _formKey,
                        fullName: _fullName,
                        phone: _phone,
                        address: _address,
                        city: _city,
                        area: _area,
                        showFieldErrors: _showFieldErrors,
                        saving: saving,
                        saveFailure: _saveFailure,
                        onSave: _save,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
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

class _EditProfileHeader extends StatelessWidget {
  const _EditProfileHeader({required this.canLeave, required this.onLeave});

  final bool canLeave;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        BosonSpacing.xs,
        BosonSpacing.xs,
        BosonSpacing.pageMargin,
        BosonSpacing.xs,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: l10n.back,
            onPressed: canLeave ? onLeave : null,
            icon: const BackButtonIcon(),
          ),
          Expanded(
            child: Text(
              l10n.editProfile,
              textAlign: TextAlign.center,
              style: type.titleMd.copyWith(color: scheme.onSurface),
            ),
          ),
          const SizedBox.square(dimension: BosonSpacing.touchTarget),
        ],
      ),
    );
  }
}

class _EditProfileBody extends StatelessWidget {
  const _EditProfileBody({
    required this.state,
    required this.formKey,
    required this.fullName,
    required this.phone,
    required this.address,
    required this.city,
    required this.area,
    required this.showFieldErrors,
    required this.saving,
    required this.saveFailure,
    required this.onSave,
  });

  final ProfileState state;
  final GlobalKey<FormState> formKey;
  final TextEditingController fullName;
  final TextEditingController phone;
  final TextEditingController address;
  final TextEditingController city;
  final TextEditingController area;
  final bool showFieldErrors;
  final bool saving;
  final Failure? saveFailure;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_keptProfile(state) != null) {
      return _EditProfileForm(
        formKey: formKey,
        fullName: fullName,
        phone: phone,
        address: address,
        city: city,
        area: area,
        showFieldErrors: showFieldErrors,
        saving: saving,
        saveFailure: saveFailure,
        onSave: onSave,
      );
    }
    final loadFailed = switch (state) {
      ProfileLoadFailure() => true,
      ProfileSaveFailure(:final profile) => profile == null,
      _ => false,
    };
    if (loadFailed) {
      return CatalogFeedback(
        title: l10n.profileCouldNotLoad,
        icon: Icons.error_outline,
        actionLabel: l10n.retry,
        onAction: () => context.read<ProfileCubit>().load(),
      );
    }
    return const EditProfileSkeleton();
  }
}

class _EditProfileForm extends StatelessWidget {
  const _EditProfileForm({
    required this.formKey,
    required this.fullName,
    required this.phone,
    required this.address,
    required this.city,
    required this.area,
    required this.showFieldErrors,
    required this.saving,
    required this.saveFailure,
    required this.onSave,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController fullName;
  final TextEditingController phone;
  final TextEditingController address;
  final TextEditingController city;
  final TextEditingController area;
  final bool showFieldErrors;
  final bool saving;
  final Failure? saveFailure;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final enabled = !saving;
    final failure = saveFailure;
    return Form(
      key: formKey,
      autovalidateMode: showFieldErrors
          ? AutovalidateMode.always
          : AutovalidateMode.disabled,
      child: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          BosonSpacing.pageMargin,
          BosonSpacing.lg,
          BosonSpacing.pageMargin,
          BosonSpacing.xl,
        ),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsetsDirectional.all(BosonSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _EditProfileField(
                    controller: fullName,
                    label: l10n.fullName,
                    enabled: enabled,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.words,
                    maxLength: UpdateProfile.fullNameMaxLength,
                    validator: (value) =>
                        _issueText(l10n, editProfileFullNameIssue(value ?? '')),
                  ),
                  const SizedBox(height: BosonSpacing.lg),
                  _EditProfileField(
                    controller: phone,
                    label: l10n.phoneNumber,
                    hint: l10n.phoneHint,
                    enabled: enabled,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    style: type.monoMd,
                    validator: (value) =>
                        _issueText(l10n, editProfilePhoneIssue(value ?? '')),
                  ),
                  const SizedBox(height: BosonSpacing.lg),
                  _EditProfileField(
                    controller: address,
                    label: l10n.addressLine,
                    enabled: enabled,
                    textInputAction: TextInputAction.next,
                    maxLines: 2,
                    maxLength: UpdateProfile.addressLineMaxLength,
                    validator: (value) => _issueText(
                      l10n,
                      editProfileAddressLineIssue(value ?? ''),
                    ),
                  ),
                  const SizedBox(height: BosonSpacing.lg),
                  _EditProfileField(
                    controller: city,
                    label: l10n.city,
                    enabled: enabled,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.words,
                    maxLength: UpdateProfile.cityMaxLength,
                    validator: (value) =>
                        _issueText(l10n, editProfileCityIssue(value ?? '')),
                  ),
                  const SizedBox(height: BosonSpacing.lg),
                  _EditProfileField(
                    controller: area,
                    label: l10n.areaOptional,
                    hint: l10n.areaHint,
                    enabled: enabled,
                    textInputAction: TextInputAction.done,
                    maxLength: UpdateProfile.areaMaxLength,
                    validator: (value) =>
                        _issueText(l10n, editProfileAreaIssue(value ?? '')),
                  ),
                  if (failure != null) ...[
                    const SizedBox(height: BosonSpacing.lg),
                    _SaveErrorBanner(
                      message: l10n.profileSaveFailed,
                      onRetry: failure is AuthFailure ? null : onSave,
                    ),
                  ],
                  const SizedBox(height: BosonSpacing.lg),
                  FilledButton(
                    onPressed: enabled ? onSave : null,
                    child: saving
                        ? _SavingLabel(label: l10n.savingProfile)
                        : Text(l10n.saveChanges),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String? _issueText(AppLocalizations l10n, EditProfileFieldIssue? issue) {
  return switch (issue) {
    null => null,
    EditProfileFieldIssue.tooLong => l10n.fieldTooLong,
    EditProfileFieldIssue.invalidPhone => l10n.invalidEgyptianPhone,
  };
}

class _EditProfileField extends StatelessWidget {
  const _EditProfileField({
    required this.controller,
    required this.label,
    required this.enabled,
    required this.validator,
    this.hint,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.style,
    this.maxLines = 1,
    this.maxLength,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool enabled;
  final FormFieldValidator<String> validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final TextStyle? style;
  final int maxLines;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: type.labelMd.copyWith(color: scheme.onSurface)),
        const SizedBox(height: BosonSpacing.xs),
        TextFormField(
          controller: controller,
          enabled: enabled,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          textCapitalization: textCapitalization,
          style: style,
          maxLines: maxLines,
          maxLength: maxLength,
          validator: validator,
          decoration: InputDecoration(hintText: hint, counterText: ''),
        ),
      ],
    );
  }
}

class _SaveErrorBanner extends StatelessWidget {
  const _SaveErrorBanner({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    final retry = onRetry;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: const BorderRadius.all(Radius.circular(BosonRadii.md)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(BosonSpacing.md),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Icon(Icons.error_outline, color: scheme.error),
              ),
              const SizedBox(width: BosonSpacing.sm),
              Expanded(
                child: Text(
                  message,
                  style: type.bodySm.copyWith(color: scheme.onErrorContainer),
                ),
              ),
              if (retry != null)
                TextButton(onPressed: retry, child: Text(l10n.retry)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavingLabel extends StatelessWidget {
  const _SavingLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: BosonSpacing.sm),
        Text(label),
      ],
    );
  }
}
