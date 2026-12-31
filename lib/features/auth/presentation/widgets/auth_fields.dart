import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:flutter/material.dart';

/// Email field with the label above the input.
class AuthEmailField extends StatelessWidget {
  /// Creates an email field.
  const AuthEmailField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.validator,
    this.enabled = true,
    this.textInputAction = TextInputAction.next,
    super.key,
  });

  /// Email controller. The field does not dispose it.
  final TextEditingController controller;

  /// Label shown above the field.
  final String label;

  /// Placeholder.
  final String hint;

  /// Form validator.
  final FormFieldValidator<String> validator;

  /// Whether the field accepts input.
  final bool enabled;

  /// Keyboard action.
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: type.labelMd.copyWith(color: scheme.onSurface)),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          enabled: enabled,
          keyboardType: TextInputType.emailAddress,
          textInputAction: textInputAction,
          autofillHints: const [AutofillHints.email],
          autocorrect: false,
          enableSuggestions: false,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            errorStyle: type.caption.copyWith(color: scheme.error),
          ),
        ),
      ],
    );
  }
}

/// Password field with a visibility toggle.
class AuthPasswordField extends StatelessWidget {
  /// Creates a password field.
  const AuthPasswordField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.validator,
    required this.obscured,
    required this.onToggle,
    required this.showLabel,
    required this.hideLabel,
    this.labelTrailing,
    this.enabled = true,
    this.textInputAction = TextInputAction.done,
    this.autofillHints = const [AutofillHints.password],
    this.onSubmitted,
    super.key,
  });

  /// Password controller. The field does not dispose it.
  final TextEditingController controller;

  /// Label shown above the field.
  final String label;

  /// Placeholder.
  final String hint;

  /// Form validator.
  final FormFieldValidator<String> validator;

  /// Whether the characters are hidden.
  final bool obscured;

  /// Switches [obscured].
  final VoidCallback onToggle;

  /// Semantic label while the password is hidden.
  final String showLabel;

  /// Semantic label while the password is visible.
  final String hideLabel;

  /// Optional control on the label row, such as "Forgot password?".
  final Widget? labelTrailing;

  /// Whether the field accepts input.
  final bool enabled;

  /// Keyboard action.
  final TextInputAction textInputAction;

  /// Autofill hint. Registration and new-password pass a new-password hint.
  final Iterable<String> autofillHints;

  /// Called when the keyboard submits the field.
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: type.labelMd.copyWith(color: scheme.onSurface),
              ),
            ),
            ?labelTrailing,
          ],
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          enabled: enabled,
          obscureText: obscured,
          textInputAction: textInputAction,
          autofillHints: autofillHints,
          autocorrect: false,
          enableSuggestions: false,
          validator: validator,
          onFieldSubmitted: onSubmitted,
          decoration: InputDecoration(
            hintText: hint,
            errorStyle: type.caption.copyWith(color: scheme.error),
            suffixIcon: Padding(
              padding: const EdgeInsetsDirectional.only(end: 3),
              child: IconButton(
                tooltip: obscured ? showLabel : hideLabel,
                onPressed: enabled ? onToggle : null,
                icon: Icon(
                  obscured
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
