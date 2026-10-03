import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../../../../shared/domain/print_models.dart';

/// Option-card grid width for the LOCAL pane: 2 columns on mobile, 3 from
/// tablet up (the wizard side panel already took its share of the window).
/// LOCAL decision via LayoutBuilder + adawyGridColumns (responsive §4.7).
int _optionColumns(double width) => adawyGridColumns(
  width,
  mobileColumns: 2,
  tabletColumns: 3,
  desktopColumns: 3,
);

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
                child: _PrintChoiceCard(
                  option: option,
                  selected: option.id == selectedId,
                  onTap: () => onSelect(option.id),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PrintChoiceCard extends StatelessWidget {
  final PrintOption option;
  final bool selected;
  final VoidCallback onTap;

  const _PrintChoiceCard({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final hint = option.hint(locale);
    final labelColor = selected ? scheme.onSecondaryContainer : scheme.onSurface;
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // AHEM wrap-starvation lesson: test fonts render every char at
            // full fontSize width — squeezed card texts ellipsize instead of
            // wrapping into tall rows (no visual change on real devices).
            Text(
              option.label(locale),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.titleSmall?.copyWith(color: labelColor),
            ),
            if (hint != null) ...[
              const SizedBox(height: 4),
              Text(
                hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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

/// Merged contact step — name + email + phone, optional company, optional
/// notes (no separate about step). The phone field is explicitly LTR so
/// digits read correctly in the RTL locale.
class PrintContactStep extends StatelessWidget {
  final PrintQuoteSpec spec;
  final ValueChanged<PrintQuoteSpec> onChanged;

  const PrintContactStep({
    super.key,
    required this.spec,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _PrintSpecTextField(
          label: str.printFieldFirstName,
          value: spec.firstName,
          onChanged: (v) => onChanged(spec.copyWith(firstName: v)),
        ),
        const SizedBox(height: 12),
        _PrintSpecTextField(
          label: str.printFieldLastName,
          value: spec.lastName,
          onChanged: (v) => onChanged(spec.copyWith(lastName: v)),
        ),
        const SizedBox(height: 12),
        _PrintSpecTextField(
          label: str.printFieldCompany,
          value: spec.company ?? '',
          onChanged: (v) => onChanged(spec.copyWith(company: v)),
        ),
        const SizedBox(height: 12),
        _PrintSpecTextField(
          label: str.printFieldEmail,
          value: spec.email,
          keyboardType: TextInputType.emailAddress,
          onChanged: (v) => onChanged(spec.copyWith(email: v)),
        ),
        const SizedBox(height: 12),
        _PrintSpecTextField(
          label: str.printFieldPhone,
          value: spec.phone,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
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

class _PrintSpecTextField extends StatelessWidget {
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboardType;
  final int maxLines;
  final TextDirection? textDirection;

  const _PrintSpecTextField({
    required this.label,
    required this.value,
    required this.onChanged,
    this.keyboardType,
    this.maxLines = 1,
    this.textDirection,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: value,
      onChanged: onChanged,
      keyboardType: keyboardType,
      maxLines: maxLines,
      textDirection: textDirection,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
