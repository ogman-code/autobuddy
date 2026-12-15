import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../format/formatters.dart';
import '../theme/app_theme.dart';
import 'glass.dart';

const fieldGap = SizedBox(height: 12);

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.required = false,
    this.helper,
    this.suffix,
    this.validator,
    this.capitalization = TextCapitalization.sentences,
    this.maxLength = 120,
    this.maxLines = 1,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final bool required;
  final String? helper;
  final String? suffix;
  final String? Function(String value)? validator;
  final TextCapitalization capitalization;
  final int maxLength;
  final int maxLines;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    autofocus: autofocus,
    textCapitalization: capitalization,
    maxLines: maxLines,
    inputFormatters: [LengthLimitingTextInputFormatter(maxLength)],
    textInputAction: maxLines > 1
        ? TextInputAction.newline
        : TextInputAction.next,
    decoration: InputDecoration(
      labelText: label,
      helperText: helper,
      suffixText: suffix,
    ),
    validator: (v) {
      final value = (v ?? '').trim();
      if (value.isEmpty) return required ? context.l.fieldRequired : null;
      return validator?.call(value);
    },
  );
}

/// Zahlenfeld mit nationaler Schreibweise.
class NumberField extends StatelessWidget {
  const NumberField({
    super.key,
    required this.controller,
    required this.label,
    required this.locale,
    this.required = false,
    this.suffix,
    this.helper,
    this.min = 0,
    this.max = double.infinity,
    this.decimals = false,
    this.autofocus = false,
    this.large = false,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String locale;
  final bool required;
  final String? suffix;
  final String? helper;
  final double min;
  final double max;
  final bool decimals;
  final bool autofocus;
  final bool large;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    autofocus: autofocus,
    onChanged: onChanged,
    keyboardType: TextInputType.numberWithOptions(decimal: decimals),
    textInputAction: TextInputAction.next,
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp(r"[\d.,'\s]")),
      LengthLimitingTextInputFormatter(14),
    ],
    style: large ? AppTheme.figures.copyWith(fontSize: 34) : null,
    decoration: InputDecoration(
      labelText: label,
      suffixText: suffix,
      helperText: helper,
    ),
    validator: (v) {
      final text = (v ?? '').trim();
      if (text.isEmpty) return required ? context.l.fieldRequired : null;
      final value = parseLocalizedNumber(text, locale);
      return value == null || value < min || value > max
          ? context.l.invalidNumber
          : null;
    },
  );
}

class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.format,
    this.first,
    this.last,
    this.clearable = true,
    this.helper,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final Formatters format;
  final DateTime? first;
  final DateTime? last;
  final bool clearable;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    Future<void> pick() async {
      final firstDate = first ?? DateTime(1950);
      final lastDate = last ?? DateTime(2100);
      var initial = value?.toLocal() ?? DateTime.now();
      if (initial.isBefore(firstDate)) initial = firstDate;
      if (initial.isAfter(lastDate)) initial = lastDate;
      final picked = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: firstDate,
        lastDate: lastDate,
      );
      if (picked != null) onChanged(dateOnly(picked));
    }

    return Semantics(
      button: true,
      child: InkWell(
        onTap: pick,
        borderRadius: BorderRadius.circular(14),
        child: InputDecorator(
          isEmpty: value == null,
          decoration: InputDecoration(
            labelText: label,
            helperText: helper,
            suffixIcon: value != null && clearable
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    tooltip: context.l.removeDate,
                    onPressed: () => onChanged(null),
                  )
                : const Icon(Icons.calendar_today_rounded, size: 20),
          ),
          child: value == null ? null : Text(format.dateLong(value!)),
        ),
      ),
    );
  }
}

class ChoiceField<T> extends StatelessWidget {
  const ChoiceField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.labelOf,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<T> options;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<T>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    borderRadius: BorderRadius.circular(14),
    dropdownColor: context.colors.panelRaised,
    items: [
      for (final o in options)
        DropdownMenuItem(
          value: o,
          child: Text(labelOf(o), overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (v) => v is T ? onChanged(v) : null,
  );
}

/// Gerüst für Formularseiten: speichern unten in Daumenreichweite, kein
/// doppeltes Absenden.
class FormPage extends StatefulWidget {
  const FormPage({
    super.key,
    required this.title,
    required this.children,
    required this.onSave,
    this.onDelete,
    this.saveLabel,
  });

  final String title;
  final List<Widget> children;

  /// Speichert und schließt bei Erfolg selbst die Seite.
  final Future<void> Function() onSave;
  final Future<void> Function()? onDelete;
  final String? saveLabel;

  @override
  State<FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<FormPage> {
  final _form = GlobalKey<FormState>();
  bool _busy = false;

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await widget.onSave();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppScaffold(
    appBar: GlassAppBar(
      title: Text(widget.title),
      actions: [
        if (widget.onDelete != null)
          BarButton(
            icon: Icons.delete_outline_rounded,
            tooltip: context.l.delete,
            onPressed: widget.onDelete,
          ),
      ],
    ),
    body: Form(
      key: _form,
      child: LayoutBuilder(
        builder: (context, box) {
          final side = box.maxWidth > 672 ? (box.maxWidth - 640) / 2 : 16.0;
          // Kein faules Laden: Die Prüfung muss jedes Feld erreichen.
          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              side,
              8 + MediaQuery.paddingOf(context).top,
              side,
              24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: widget.children,
            ),
          );
        },
      ),
    ),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: FilledButton(
        onPressed: _busy ? null : _submit,
        child: Text(widget.saveLabel ?? context.l.save),
      ),
    ),
  );
}

extension ControllerText on TextEditingController {
  /// Getrimmter Inhalt, `null` wenn leer.
  String? get value0 => text.trim().isEmpty ? null : text.trim();
}
