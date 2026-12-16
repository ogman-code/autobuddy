import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/form_fields.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../scan/data/text_scanner.dart';
import '../../scan/domain/scan_parser.dart';
import '../../settings/data/settings_controller.dart';
import '../data/expense_repository.dart';
import '../domain/expense_stats.dart';
import 'expense_labels.dart';

class ExpenseFormScreen extends ConsumerStatefulWidget {
  const ExpenseFormScreen({super.key, this.expense});
  final Expense? expense;

  @override
  ConsumerState<ExpenseFormScreen> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends ConsumerState<ExpenseFormScreen> {
  late final Expense? _old = widget.expense;
  late final Formatters _fmt = ref.read(formattersProvider);
  late final Vehicle? _vehicle = _old == null
      ? ref.read(activeVehicleProvider).value
      : ref.read(vehicleByIdProvider(_old.vehicleId)).value;

  /// Bestehende Ausgaben behalten ihre Währung.
  late final String _currency = _old?.currency ?? _fmt.currency;

  late final _amount = TextEditingController(
    text: _old == null
        ? null
        : _fmt.moneyInput(_old.amountMinor, code: _currency),
  );
  late final _note = TextEditingController(text: _old?.note);
  final _quantity = TextEditingController();
  final _odometer = TextEditingController();

  late ExpenseCategory _category = _old != null
      ? ExpenseCategory.parse(_old.category)
      : _vehicle?.fuel == FuelType.electric
      ? ExpenseCategory.charging
      : ExpenseCategory.fuel;
  late DateTime _date = _old?.occurredAt.toLocal() ?? DateTime.now();
  late Recurrence _recurrence = _old == null
      ? Recurrence.none
      : Recurrence.parse(_old.recurrence);
  late DateTime? _end = _old?.recurrenceEnd;
  bool _full = true;

  /// Einheit, in der eine bestehende Füllung erfasst wurde.
  String? _unit;

  bool get _isEnergy => _category.group == ExpenseGroup.energy;
  String get _fuelUnit =>
      _unit ?? (_vehicle?.fuel == FuelType.cng ? 'kg' : 'l');

  @override
  void initState() {
    super.initState();
    if (_old != null && _isEnergy) _loadEnergy(_old.id);
  }

  Future<void> _loadEnergy(String id) async {
    final e = await ref.read(expenseRepositoryProvider).energyOf(id);
    if (e == null || !mounted) return;
    setState(() {
      _quantity.text = _plain(e.quantityMilli / 1000);
      _full = e.isFull;
      if (_category == ExpenseCategory.fuel) _unit = e.unit;
      if (e.odometerM != null) {
        _odometer.text = _fmt.distanceInput(e.odometerM!);
      }
    });
  }

  /// Volle Genauigkeit ohne Tausenderpunkt, sonst liest das Formular
  /// „1.234“ beim Speichern anders ein.
  String _plain(double v) {
    final text = v.toStringAsFixed(2);
    return _fmt.locale == 'en' ? text : text.replaceAll('.', ',');
  }

  @override
  void dispose() {
    for (final c in [_amount, _note, _quantity, _odometer]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final quantity = _isEnergy ? _fmt.parseNumber(_quantity.text) : null;
    final ok = await guarded(
      context,
      () => ref
          .read(expenseRepositoryProvider)
          .save(
            id: _old?.id,
            vehicleId: _vehicle!.id,
            category: _category,
            amountMinor: _fmt.parseMoney(_amount.text, code: _currency)!,
            currency: _currency,
            occurredAt: _date,
            recurrence: _isEnergy ? Recurrence.none : _recurrence,
            recurrenceEnd: _isEnergy || _recurrence == Recurrence.none
                ? null
                : _end,
            note: _note.value0,
            energy: quantity == null || quantity <= 0
                ? null
                : EnergyInput(
                    quantityMilli: (quantity * 1000).round(),
                    isFull: _full,
                    odometerM: _fmt.parseDistance(_odometer.text),
                    unit: _fuelUnit,
                  ),
          ),
    );
    if (ok && mounted) context.pop();
  }

  void _applyScan(List<ScanLine> lines) {
    final now = DateTime.now();
    final scan = ReceiptParser.parse(
      lines,
      now: now,
      monthFirst: _currency == 'USD',
    );
    if (scan.isEmpty) return showMessage(context, context.l.scanNothing);
    setState(() {
      if (scan.amount case final a?) _amount.text = _plain(a);
      if (scan.quantity case final q?) {
        _category = scan.unit == 'kWh'
            ? ExpenseCategory.charging
            : ExpenseCategory.fuel;
        _unit = scan.unit == 'kWh' ? null : scan.unit;
        _quantity.text = _plain(q);
      }
      if (scan.date case final d?) {
        _date = DateUtils.isSameDay(d, now) ? now : d;
      }
    });
    showMessage(context, context.l.scanCheck);
  }

  Future<void> _delete() async {
    if (!await confirmDelete(context) || !mounted) return;
    final ok = await guarded(
      context,
      () => ref.read(expenseRepositoryProvider).delete(_old!.id),
    );
    if (ok && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final charging = _category == ExpenseCategory.charging;
    final canScan = _old == null && ref.watch(textScannerProvider).isSupported;
    return FormPage(
      title: _old == null ? l.addExpense : l.editExpense,
      onSave: _save,
      onDelete: _old == null ? null : _delete,
      children: [
        if (canScan) ...[
          ScanButton(label: l.scanReceipt, onScanned: _applyScan),
          const SizedBox(height: 20),
        ],
        NumberField(
          controller: _amount,
          label: l.amount,
          locale: _fmt.locale,
          suffix: _currency,
          required: true,
          decimals: true,
          large: true,
          min: .01,
          max: 10000000,
          // Sonst verdeckt die Tastatur gleich das halbe Formular.
          autofocus: _old == null && !canScan,
        ),
        fieldGap,
        ChoiceField(
          key: ValueKey(_category),
          label: l.category,
          value: _category,
          options: ExpenseCategory.values,
          labelOf: (c) => expenseLabel(l, c),
          onChanged: (c) => setState(() => _category = c),
        ),
        fieldGap,
        DateField(
          label: l.date,
          value: _date,
          format: _fmt,
          clearable: false,
          // Wiederkehrende Zahlungen dürfen in der Zukunft beginnen.
          last: _recurrence == Recurrence.none || _isEnergy
              ? DateTime.now()
              : null,
          onChanged: (d) => setState(() {
            final now = DateTime.now();
            // Heute behält die Uhrzeit, sonst läge der Tachostand von der
            // Zapfsäule vor einer Ablesung vom selben Morgen.
            _date = DateUtils.isSameDay(d, now) ? now : d!;
          }),
        ),
        if (_isEnergy) ...[
          const SizedBox(height: 20),
          NumberField(
            controller: _quantity,
            label: charging
                ? l.quantityKwh
                : _fuelUnit == 'kg'
                ? l.quantityKg
                : l.quantityLitres,
            locale: _fmt.locale,
            suffix: charging ? 'kWh' : _fuelUnit,
            decimals: true,
            max: 2000,
          ),
          fieldGap,
          NumberField(
            controller: _odometer,
            label: l.odometer,
            locale: _fmt.locale,
            suffix: _fmt.distanceUnit,
            max: 5000000,
          ),
          SwitchListTile.adaptive(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            title: Text(charging ? l.fullCharge : l.fullTank),
            value: _full,
            onChanged: (v) => setState(() => _full = v),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(l.fullTankHint, style: context.text.bodySmall),
          ),
        ] else ...[
          fieldGap,
          ChoiceField(
            label: l.recurrence,
            value: _recurrence,
            options: Recurrence.values,
            labelOf: (r) => recurrenceLabel(l, r),
            onChanged: (r) => setState(() => _recurrence = r),
          ),
          if (_recurrence != Recurrence.none) ...[
            fieldGap,
            DateField(
              label: l.recurrenceEnd,
              value: _end,
              format: _fmt,
              first: _date,
              onChanged: (d) => setState(() => _end = d),
            ),
          ],
        ],
        const SizedBox(height: 20),
        AppTextField(
          controller: _note,
          label: l.note,
          maxLength: 300,
          maxLines: 2,
        ),
      ],
    );
  }
}
