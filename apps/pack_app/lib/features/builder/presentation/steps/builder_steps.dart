import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/pack_models.dart';

/// Step 1/3/4/5/7 (layers, size, material, finish, quantity) —
/// single-select grid of option cards.
class ChoiceStep extends StatelessWidget {
  final List<BuildOption> options;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final bool showHints;

  const ChoiceStep({
    super.key,
    required this.options,
    required this.selectedId,
    required this.onSelect,
    this.showHints = false,
  });

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    return AdawyOptionCardGrid(
      options: [
        for (final option in options)
          AdawyOptionCardData(
            id: option.id,
            label: option.label(locale),
            hint: showHints ? option.hint(locale) : null,
          ),
      ],
      selectedIds: {?selectedId},
      onSelect: onSelect,
    );
  }
}

/// Step 6 (extras)  multi-select.
class ExtrasStep extends StatelessWidget {
  final List<String> selected;
  final ValueChanged<String> onToggle;

  const ExtrasStep({super.key, required this.selected, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    return AdawyOptionCardGrid(
      options: [
        for (final option in buildOptions.extras)
          AdawyOptionCardData(id: option.id, label: option.label(locale)),
      ],
      selectedIds: selected.toSet(),
      onSelect: onToggle,
      multi: true,
    );
  }
}

/// Step 8 (about you)  free-text fields.
class AboutStep extends StatelessWidget {
  final BuildSpec spec;
  final ValueChanged<BuildSpec> onChanged;

  const AboutStep({super.key, required this.spec, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    // Validators mirror the cubit's canProceed for step 7 exactly  the
    // inline error and the Next gate can never disagree.
    String? required(String v) => v.trim().isEmpty ? str.packErrRequired : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SpecTextField(
          label: str.packFieldFirstName,
          value: spec.firstName,
          validator: required,
          onChanged: (v) => onChanged(spec.copyWith(firstName: v)),
        ),
        const SizedBox(height: 12),
        _SpecTextField(
          label: str.packFieldLastName,
          value: spec.lastName,
          validator: required,
          onChanged: (v) => onChanged(spec.copyWith(lastName: v)),
        ),
        const SizedBox(height: 12),
        _SpecTextField(
          label: str.packFieldCompany,
          value: spec.company,
          onChanged: (v) => onChanged(spec.copyWith(company: v)),
        ),
        const SizedBox(height: 12),
        _SpecTextField(
          label: str.packFieldCountry,
          value: spec.country,
          onChanged: (v) => onChanged(spec.copyWith(country: v)),
        ),
      ],
    );
  }
}

/// Step 9 (contact)  email + phone + notes.
class ContactStep extends StatelessWidget {
  final BuildSpec spec;
  final ValueChanged<BuildSpec> onChanged;

  const ContactStep({super.key, required this.spec, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    // Validators mirror the cubit's canProceed for step 8 exactly.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SpecTextField(
          label: str.packFieldEmail,
          value: spec.email,
          keyboardType: TextInputType.emailAddress,
          validator: (v) => _isValidEmail(v) ? null : str.packErrEmail,
          onChanged: (v) => onChanged(spec.copyWith(email: v)),
        ),
        const SizedBox(height: 12),
        _SpecTextField(
          label: str.packFieldPhone,
          value: spec.phone,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          validator: (v) => isValidEgyptianPhone(v) ? null : str.packErrPhone,
          onChanged: (v) => onChanged(spec.copyWith(phone: v)),
        ),
        const SizedBox(height: 12),
        _SpecTextField(
          label: str.packFieldNotes,
          value: spec.notes,
          maxLines: 3,
          onChanged: (v) => onChanged(spec.copyWith(notes: v)),
        ),
      ],
    );
  }
}

/// PACK-R1 validate-on-leave: the gate contract for one field  mirrors
/// [BagBuilderState.canProceed] so the inline error and the Next gate can
/// never disagree. null = valid/optional.
typedef _SpecFieldValidator = String? Function(String value);

class _SpecTextField extends StatefulWidget {
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboardType;
  final int maxLines;
  final TextDirection? textDirection;

  /// Evaluated when focus LEAVES the field (and on every change while an
  /// error is showing)  never on first build, so untouched fields stay
  /// quiet until the user has actually been there.
  final _SpecFieldValidator? validator;

  const _SpecTextField({
    required this.label,
    required this.value,
    required this.onChanged,
    this.keyboardType,
    this.maxLines = 1,
    this.textDirection,
    this.validator,
  });

  @override
  State<_SpecTextField> createState() => _SpecTextFieldState();
}

class _SpecTextFieldState extends State<_SpecTextField> {
  late final FocusNode _focus = FocusNode()..addListener(_onFocusChanged);

  /// Latest text  [TextFormField] keeps its edit state internally
  /// (initialValue is only read once), so onChanged is the source of truth.
  late String _latest = widget.value;

  String? _error;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (_focus.hasFocus) return;
    // Focus LEFT the field  the "leave" moment. Validate now: early but
    // honest feedback while the invalid value is still on screen.
    setState(() => _error = widget.validator?.call(_latest));
  }

  void _handleChanged(String v) {
    _latest = v;
    widget.onChanged(v);
    // Once an error is visible, re-validate live so it clears the moment
    // the value becomes valid (no leave required the second time).
    if (_error != null) setState(() => _error = widget.validator?.call(v));
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: widget.value,
      onChanged: _handleChanged,
      keyboardType: widget.keyboardType,
      maxLines: widget.maxLines,
      textDirection: widget.textDirection,
      focusNode: _focus,
      decoration: InputDecoration(
        labelText: widget.label,
        errorText: _error,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

final RegExp _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Mirrors the server email gate: supabase/functions/_shared/validate.ts:6-9
/// (isValidEmail) on the RAW string, exactly as the server measures it.
/// No trim, same 3..254 length window, same ^[^@\s]+@[^@\s]+\.[^@\s]+$
/// shape (dot-required TLD, no whitespace). Server stays the strict
/// floor; this is the client-side catch-up.
bool _isValidEmail(String email) =>
    email.length >= 3 &&
    email.length <= 254 &&
    _emailShape.hasMatch(email);
