import 'package:adawy_l10n/app_strings_pack.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/pack_models.dart';

/// Option-card grid width for the LOCAL pane: 2 columns on mobile, 3 from
/// tablet up (the wizard side panel already took its share of the window).
int _optionColumns(double width) => adawyGridColumns(
  width,
  mobileColumns: 2,
  tabletColumns: 3,
  desktopColumns: 3,
);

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
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = _optionColumns(constraints.maxWidth);
        final cardWidth = (constraints.maxWidth - 8 * (cols - 1)) / cols;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.start,
          children: [
            for (final option in options)
              SizedBox(
                width: cardWidth,
                child: _ChoiceCard(
                  option: option,
                  selected: option.id == selectedId,
                  showHint: showHints,
                  onTap: () => onSelect(option.id),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Step 6 (extras) — multi-select.
class ExtrasStep extends StatelessWidget {
  final List<String> selected;
  final ValueChanged<String> onToggle;

  const ExtrasStep({super.key, required this.selected, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = _optionColumns(constraints.maxWidth);
        final cardWidth = (constraints.maxWidth - 8 * (cols - 1)) / cols;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.start,
          children: [
            for (final option in buildOptions.extras)
              SizedBox(
                width: cardWidth,
                child: _ChoiceCard(
                  option: option,
                  selected: selected.contains(option.id),
                  multi: true,
                  onTap: () => onToggle(option.id),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  final BuildOption option;
  final bool selected;
  final bool multi;
  final bool showHint;
  final VoidCallback onTap;

  const _ChoiceCard({
    required this.option,
    required this.selected,
    required this.onTap,
    this.multi = false,
    this.showHint = false,
  });

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final hint = showHint ? option.hint(locale) : null;
    final labelColor = selected
        ? scheme.onSecondaryContainer
        : scheme.onSurface;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? scheme.secondaryContainer
              : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? scheme.secondary : scheme.outlineVariant,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: multi
            ? Row(
                children: [
                  if (selected)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: Icon(
                        Icons.check_circle_rounded,
                        size: 18,
                        color: scheme.secondary,
                      ),
                    ),
                  Expanded(
                    child: Text(
                      option.label(locale),
                      style: tt.titleSmall?.copyWith(color: labelColor),
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    option.label(locale),
                    style: tt.titleSmall?.copyWith(color: labelColor),
                  ),
                  if (hint != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      hint,
                      style: tt.labelSmall?.copyWith(
                        color: selected
                            ? scheme.onSecondaryContainer
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Step 8 (about you) — free-text fields.
class AboutStep extends StatelessWidget {
  final BuildSpec spec;
  final ValueChanged<BuildSpec> onChanged;

  const AboutStep({super.key, required this.spec, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    // Validators mirror the cubit's canProceed for step 7 exactly — the
    // inline error and the Next gate can never disagree.
    String? required(String v) =>
        v.trim().isEmpty ? str.packErrRequired : null;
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

/// Step 9 (contact) — email + phone + notes.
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
          validator: (v) => v.contains('@') ? null : str.packErrEmail,
          onChanged: (v) => onChanged(spec.copyWith(email: v)),
        ),
        const SizedBox(height: 12),
        _SpecTextField(
          label: str.packFieldPhone,
          value: spec.phone,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          validator: (v) =>
              v.trim().length >= 6 ? null : str.packErrPhone,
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

/// PACK-R1 validate-on-leave: the gate contract for one field — mirrors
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
  /// error is showing) — never on first build, so untouched fields stay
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

  /// Latest text — [TextFormField] keeps its edit state internally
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
    // Focus LEFT the field — the "leave" moment. Validate now: early but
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
