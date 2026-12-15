import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/form_fields.dart';
import '../../maintenance/data/maintenance_repository.dart';
import '../../maintenance/domain/maintenance_schedule.dart';
import '../../settings/data/settings_controller.dart';
import '../data/vehicle_repository.dart';
import 'garage_screens.dart';
import 'vehicle_photo.dart';

class VehicleFormScreen extends ConsumerStatefulWidget {
  const VehicleFormScreen({super.key, this.vehicle});
  final Vehicle? vehicle;

  @override
  ConsumerState<VehicleFormScreen> createState() => _VehicleFormState();
}

class _VehicleFormState extends ConsumerState<VehicleFormScreen> {
  late final Vehicle? _old = widget.vehicle;
  late final Formatters _fmt = ref.read(formattersProvider);

  late final _make = TextEditingController(text: _old?.make);
  late final _model = TextEditingController(text: _old?.model);
  late final _year = TextEditingController(text: _old?.modelYear?.toString());
  late final _plate = TextEditingController(text: _old?.plate);
  late final _vin = TextEditingController(text: _old?.vin);
  late final _engine = TextEditingController(text: _old?.engine);
  late final _power = TextEditingController(text: _old?.powerKw?.toString());
  late final _color = TextEditingController(text: _old?.color);
  late final _price = TextEditingController(
    text: _old?.purchasePriceMinor == null
        ? null
        : _fmt.moneyInput(_old!.purchasePriceMinor!),
  );
  final _odometer = TextEditingController();
  final _oilKm = TextEditingController();

  late FuelType _fuel = _old?.fuel ?? FuelType.petrol;
  late DateTime? _registration = _old?.firstRegistration;
  late DateTime? _purchase = _old?.purchaseDate;
  late String? _photo = _old?.photoFile;
  DateTime? _tuv;
  DateTime? _inspection;
  DateTime? _oil;

  List<TextEditingController> get _all => [
    _make,
    _model,
    _year,
    _plate,
    _vin,
    _engine,
    _power,
    _color,
    _price,
    _odometer,
    _oilKm,
  ];

  @override
  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final l = context.l;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (value, icon, label) in [
              ('camera', Icons.photo_camera_rounded, l.photoCamera),
              ('gallery', Icons.photo_library_rounded, l.photoGallery),
              if (_photo != null)
                ('remove', Icons.delete_outline_rounded, l.photoRemove),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(label),
                onTap: () => Navigator.pop(context, value),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'remove') return setState(() => _photo = null);
    try {
      final name = await ref
          .read(photoStoreProvider)
          .pick(choice == 'camera' ? ImageSource.camera : ImageSource.gallery);
      if (name != null && mounted) setState(() => _photo = name);
    } on PlatformException {
      // Zugriff verweigert oder keine Kamera vorhanden.
      if (mounted) showMessage(context, l.errorGeneric);
    }
  }

  Future<void> _save() async {
    final repo = ref.read(vehicleRepositoryProvider);
    final data = VehiclesCompanion(
      make: Value(_make.value0!),
      model: Value(_model.value0!),
      modelYear: Value(int.tryParse(_year.text.trim())),
      firstRegistration: Value(_registration?.toUtc()),
      plate: Value(_plate.value0?.toUpperCase()),
      vin: Value(_vin.value0?.toUpperCase()),
      fuelType: Value(_fuel.name),
      engine: Value(_engine.value0),
      powerKw: Value(int.tryParse(_power.text.trim())),
      purchaseDate: Value(_purchase?.toUtc()),
      purchasePriceMinor: Value(_fmt.parseMoney(_price.text)),
      color: Value(_color.value0),
      photoFile: Value(_photo),
    );
    final ok = await guarded(context, () async {
      if (_old != null) {
        await repo.update(_old.id, data);
      } else {
        final db = ref.read(vehicleRepositoryProvider);
        final id = await db.create(
          data,
          odometerM: _fmt.parseDistance(_odometer.text)!,
        );
        await _createTasks(id);
        await ref.read(settingsProvider.notifier).selectVehicle(id);
      }
      final previous = _old?.photoFile;
      if (previous != null && previous != _photo) {
        await ref.read(photoStoreProvider).delete(previous);
      }
    });
    if (ok && mounted) context.pop();
  }

  /// Bekannte Wartungsstände übernehmen. Intervalle bleiben leer, weil nur das
  /// Serviceheft sie kennt.
  Future<void> _createTasks(String vehicleId) async {
    final repo = ref.read(maintenanceRepositoryProvider);
    if (_tuv != null) {
      await repo.save(
        vehicleId: vehicleId,
        type: MaintenanceType.tuv,
        plan: MaintenancePlan(fixedDueDate: _tuv),
      );
    }
    if (_inspection != null) {
      await repo.save(
        vehicleId: vehicleId,
        type: MaintenanceType.inspection,
        plan: MaintenancePlan(lastDoneAt: _inspection),
      );
    }
    final oilKm = _fmt.parseDistance(_oilKm.text);
    if (_oil != null || oilKm != null) {
      await repo.save(
        vehicleId: vehicleId,
        type: MaintenanceType.oil,
        plan: MaintenancePlan(lastDoneAt: _oil, lastDoneM: oilKm),
      );
    }
  }

  Future<void> _delete() async {
    final ok = await confirmDelete(context, body: context.l.deleteVehicleBody);
    if (!ok || !mounted) return;
    final done = await guarded(context, () async {
      await ref.read(vehicleRepositoryProvider).delete(_old!.id);
      if (_old.photoFile != null) {
        await ref.read(photoStoreProvider).delete(_old.photoFile!);
      }
    });
    if (done && mounted) context.go('/garage');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final now = DateTime.now();
    return FormPage(
      title: _old == null ? l.addVehicle : l.editVehicle,
      onSave: _save,
      onDelete: _old == null ? null : _delete,
      children: [
        Semantics(
          button: true,
          label: l.vehiclePhoto,
          child: GestureDetector(
            onTap: _pickPhoto,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppTheme.radius),
              child: Container(
                height: 150,
                color: context.colors.panel,
                child: VehiclePhoto(
                  name: _photo,
                  placeholder: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_a_photo_rounded,
                        size: 30,
                        color: context.colors.textMuted,
                      ),
                      const SizedBox(height: 8),
                      Text(l.vehiclePhoto, style: context.text.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        SectionTitle(l.sectionBasics),
        AppTextField(
          controller: _make,
          label: l.make,
          required: true,
          maxLength: 60,
        ),
        fieldGap,
        AppTextField(
          controller: _model,
          label: l.model,
          required: true,
          maxLength: 60,
        ),
        if (_old == null) ...[
          fieldGap,
          NumberField(
            controller: _odometer,
            label: l.odometer,
            locale: _fmt.locale,
            suffix: _fmt.distanceUnit,
            required: true,
            max: 5000000,
          ),
        ],
        fieldGap,
        ChoiceField(
          label: l.fuelType,
          value: _fuel,
          options: FuelType.values,
          labelOf: (f) => fuelLabel(l, f),
          onChanged: (f) => setState(() => _fuel = f),
        ),
        fieldGap,
        AppTextField(
          controller: _plate,
          label: l.plate,
          capitalization: TextCapitalization.characters,
          maxLength: 15,
        ),
        if (_old == null) ...[
          SectionTitle(l.maintenance),
          DateField(
            label: l.nextTuv,
            value: _tuv,
            format: _fmt,
            onChanged: (d) => setState(() => _tuv = d),
          ),
          fieldGap,
          DateField(
            label: '${l.mtInspection}: ${l.lastDoneDate}',
            value: _inspection,
            format: _fmt,
            last: now,
            onChanged: (d) => setState(() => _inspection = d),
          ),
          if (_fuel != FuelType.electric) ...[
            fieldGap,
            DateField(
              label: '${l.mtOil}: ${l.lastDoneDate}',
              value: _oil,
              format: _fmt,
              last: now,
              onChanged: (d) => setState(() => _oil = d),
            ),
            fieldGap,
            NumberField(
              controller: _oilKm,
              label: '${l.mtOil}: ${l.lastDoneKm}',
              locale: _fmt.locale,
              suffix: _fmt.distanceUnit,
              max: 5000000,
            ),
          ],
        ],
        SectionTitle(l.sectionTech),
        TextFormField(
          controller: _year,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(4),
          ],
          decoration: InputDecoration(labelText: l.modelYear),
          validator: (v) {
            if (v == null || v.isEmpty) return null;
            final y = int.parse(v);
            return y < 1886 || y > now.year + 1 ? l.invalidNumber : null;
          },
        ),
        fieldGap,
        DateField(
          label: l.firstRegistration,
          value: _registration,
          format: _fmt,
          last: now,
          onChanged: (d) => setState(() => _registration = d),
        ),
        fieldGap,
        AppTextField(controller: _engine, label: l.engine, maxLength: 60),
        fieldGap,
        ValueListenableBuilder(
          valueListenable: _power,
          builder: (context, value, _) {
            final kw = int.tryParse(value.text);
            return TextFormField(
              controller: _power,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              decoration: InputDecoration(
                labelText: l.powerKw,
                suffixText: kw == null ? null : '${kwToPs(kw)} PS',
              ),
            );
          },
        ),
        fieldGap,
        AppTextField(
          controller: _vin,
          label: l.vin,
          capitalization: TextCapitalization.characters,
          maxLength: 17,
          validator: (v) =>
              RegExp(r'^[A-HJ-NPR-Z0-9]{17}$').hasMatch(v.toUpperCase())
              ? null
              : l.vinInvalid,
        ),
        fieldGap,
        AppTextField(controller: _color, label: l.vehicleColor, maxLength: 40),
        SectionTitle(l.sectionPurchase),
        DateField(
          label: l.purchaseDate,
          value: _purchase,
          format: _fmt,
          last: now,
          onChanged: (d) => setState(() => _purchase = d),
        ),
        fieldGap,
        NumberField(
          controller: _price,
          label: l.purchasePrice,
          locale: _fmt.locale,
          suffix: _fmt.currency,
          decimals: true,
          max: 100000000,
        ),
      ],
    );
  }
}
