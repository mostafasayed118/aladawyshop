import 'package:adawy_l10n/app_strings_print.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../../../../shared/domain/print_models.dart';
import '../cubit/print_quote_cubit.dart';

/// Option-group steps (paper/size/finish/quantity) — single-select grid of
/// option cards, data-driven over [PrintOptionGroup.options].
class PrintChoiceStep extends StatelessWidget {
  final List<PrintOption> options;
  final String? selectedId;
  final ValueChanged<String> onSelect;

  const PrintChoiceStep({
    super.key,
    required this.options,
    required this.selectedId,
    required this.onSelect,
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
            hint: option.hint(locale),
          ),
      ],
      selectedIds: {?selectedId},
      onSelect: onSelect,
    );
  }
}

/// Merged contact step — name + email + phone, optional company, optional
/// notes (no separate about step). The phone field is explicitly LTR so
/// digits read correctly in the RTL locale. Required fields validate on
/// FOCUS-LOSS (PRINT-R1): typing stays quiet, leaving an invalid field
/// raises its localized error; the submit gate never changes.
class PrintContactStep extends StatelessWidget {
  final PrintQuoteState state;
  final ValueChanged<PrintQuoteSpec> onChanged;

  const PrintContactStep({
    super.key,
    required this.state,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final spec = state.spec;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PrintValidatedTextField(
          label: str.printFieldFirstName,
          value: spec.firstName,
          valid: state.contactFieldValid('firstName'),
          errorText: str.printErrRequired,
          onChanged: (v) => onChanged(spec.copyWith(firstName: v)),
        ),
        const SizedBox(height: 12),
        PrintValidatedTextField(
          label: str.printFieldLastName,
          value: spec.lastName,
          valid: state.contactFieldValid('lastName'),
          errorText: str.printErrRequired,
          onChanged: (v) => onChanged(spec.copyWith(lastName: v)),
        ),
        const SizedBox(height: 12),
        _PrintSpecTextField(
          label: str.printFieldCompany,
          value: spec.company ?? '',
          onChanged: (v) => onChanged(spec.copyWith(company: v)),
        ),
        const SizedBox(height: 12),
        PrintValidatedTextField(
          label: str.printFieldEmail,
          value: spec.email,
          keyboardType: TextInputType.emailAddress,
          valid: state.contactFieldValid('email'),
          errorText: str.printErrEmail,
          onChanged: (v) => onChanged(spec.copyWith(email: v)),
        ),
        const SizedBox(height: 12),
        PrintValidatedTextField(
          label: str.printFieldPhone,
          value: spec.phone,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          valid: state.contactFieldValid('phone'),
          errorText: str.printErrPhone,
          onChanged: (v) => onChanged(spec.copyWith(phone: v)),
        ),
        const SizedBox(height: 12),
        _PrintSpecTextField(
          label: str.printFieldNotes,
          value: spec.notes,
          maxLines: 3,
          onChanged: (v) => onChanged(spec.copyWith(notes: v)),
        ),
      ],
    );
  }
}

/// PRINT-R1: field validation fires on focus-loss. The error shows only
/// after the user LEFT the field while it was invalid — typing never
/// surfaces errors, and once raised the error clears live as soon as the
/// value becomes valid (rebuild re-reads [valid]). [valid] carries the
/// caller's per-field rule; this widget owns only the timing.
class PrintValidatedTextField extends StatefulWidget {
  final String label;
  final String? hint;
  final String value;
  final bool valid;
  final String errorText;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboardType;
  final int maxLines;
  final TextDirection? textDirection;

  const PrintValidatedTextField({
    super.key,
    required this.label,
    required this.value,
    required this.valid,
    required this.errorText,
    required this.onChanged,
    this.hint,
    this.keyboardType,
    this.maxLines = 1,
    this.textDirection,
  });

  @override
  State<PrintValidatedTextField> createState() =>
      _PrintValidatedTextFieldState();
}

class _PrintValidatedTextFieldState extends State<PrintValidatedTextField> {
  bool _leftInvalid = false;

  @override
  Widget build(BuildContext context) {
    final showError = _leftInvalid && !widget.valid;
    return Focus(
      onFocusChange: (focused) {
        if (!focused && !widget.valid && !_leftInvalid) {
          setState(() => _leftInvalid = true);
        }
      },
      child: TextFormField(
        initialValue: widget.value,
        onChanged: widget.onChanged,
        keyboardType: widget.keyboardType,
        maxLines: widget.maxLines,
        textDirection: widget.textDirection,
        decoration: InputDecoration(
          labelText: widget.label,
          hintText: widget.hint,
          errorText: showError ? widget.errorText : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}

class _PrintSpecTextField extends StatelessWidget {
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final int maxLines;

  const _PrintSpecTextField({
    required this.label,
    required this.value,
    required this.onChanged,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: value,
      onChanged: onChanged,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
