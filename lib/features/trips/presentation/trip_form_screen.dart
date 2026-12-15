import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/format/formatters.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/form_fields.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../garage/presentation/garage_screens.dart' show sourceLabel;
import '../../mileage/domain/odometer_calculator.dart';
import '../../settings/data/settings_controller.dart';
import '../data/trip_repository.dart';
import 'trips_screen.dart';

class TripFormScreen extends ConsumerStatefulWidget {
  const TripFormScreen({super.key, this.trip});
  final Trip? trip;

  @override
  ConsumerState<TripFormScreen> createState() => _TripFormState();
}

class _TripFormState extends ConsumerState<TripFormScreen> {
  late final Trip? _old = widget.trip;
  late final Formatters _fmt = ref.read(formattersProvider);

  late final _distance = TextEditingController(
    text: _old == null ? null : _fmt.distanceInput(_old.distanceM, digits: 1),
  );
  late final _from = TextEditingController(text: _old?.startLabel);
  late final _to = TextEditingController(text: _old?.endLabel);
  late final _note = TextEditingController(text: _old?.note);

  late DateTime _start;
  late DateTime _end;
  late TripCategory _category = _old == null
      ? TripCategory.private
      : TripCategory.parse(_old.category);
  late String? _vehicleId =
      _old?.vehicleId ?? ref.read(activeVehicleProvider).value?.id;

  @override
  void initState() {
    super.initState();
    final now = ref.read(clockProvider)();
    _end =
        _old?.endedAt.toLocal() ??
        DateTime(now.year, now.month, now.day, now.hour, now.minute);
    _start =
        _old?.startedAt.toLocal() ?? _end.subtract(const Duration(minutes: 30));
  }

  @override
  void dispose() {
    for (final c in [_distance, _from, _to, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickTime({required bool start}) async {
    final current = start ? _start : _end;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (t == null) return;
    setState(() {
      final next = DateTime(
        _start.year,
        _start.month,
        _start.day,
        t.hour,
        t.minute,
      );
      start ? _start = next : _end = next;
      _alignEnd();
    });
  }

  void _setDate(DateTime d) => setState(() {
    _start = DateTime(d.year, d.month, d.day, _start.hour, _start.minute);
    _alignEnd();
  });

  /// Das Ende liegt am Starttag oder, bei Fahrten über Mitternacht, am Tag
  /// danach.
  void _alignEnd() {
    _end = DateTime(
      _start.year,
      _start.month,
      _start.day,
      _end.hour,
      _end.minute,
    );
    if (_end.isBefore(_start)) {
      _end = DateTime(
        _end.year,
        _end.month,
        _end.day + 1,
        _end.hour,
        _end.minute,
      );
    }
  }

  String? _problem(int meters) {
    final l = context.l;
    if (!_end.isAfter(_start)) return l.tripEndBeforeStart;
    if (_end.isAfter(
      ref.read(clockProvider)().add(const Duration(minutes: 1)),
    )) {
      return l.tripInFuture;
    }
    // 300 km/h im Schnitt ist keine Autofahrt, sondern ein Tippfehler.
    if (meters / _end.difference(_start).inSeconds > 83) return l.tripTooFast;
    return null;
  }

  Future<void> _save() async {
    final repo = ref.read(tripRepositoryProvider);
    final meters = _fmt.parseDistance(_distance.text)!;
    var problem = _problem(meters);
    final vehicleId = _vehicleId;
    if (problem == null &&
        vehicleId != null &&
        await repo.hasOverlap(
          vehicleId: vehicleId,
          start: _start,
          end: _end,
          exceptId: _old?.id,
        )) {
      if (!mounted) return;
      problem = context.l.tripOverlap;
    }
    if (!mounted) return;
    if (problem != null) return showMessage(context, problem);

    final ok = await guarded(context, () async {
      if (_old == null) {
        await repo.add(
          vehicleId: vehicleId!,
          startedAt: _start,
          endedAt: _end,
          distanceM: meters,
          status: TripStatus.confirmed,
          source: MileageSource.manual,
          category: _category,
          startLabel: _from.value0,
          endLabel: _to.value0,
          note: _note.value0,
        );
      } else {
        // Unveränderte Felder nicht neu schreiben: Anzeige rundet, und
        // Sekunden der GPS-Aufzeichnung gingen sonst verloren.
        final sameDistance =
            _distance.text == _fmt.distanceInput(_old.distanceM, digits: 1);
        await repo.update(
          _old.id,
          TripsCompanion(
            startedAt: Value(_start.toUtc()),
            endedAt: Value(_end.toUtc()),
            distanceM: Value(sameDistance ? _old.distanceM : meters),
            vehicleId: Value(vehicleId),
            status: vehicleId == null
                ? const Value.absent()
                : Value(TripStatus.confirmed.name),
            rejectionReason: vehicleId == null
                ? const Value.absent()
                : const Value(null),
            category: Value(_category.name),
            startLabel: Value(_from.value0),
            endLabel: Value(_to.value0),
            note: Value(_note.value0),
          ),
        );
      }
    });
    if (ok && mounted) context.pop();
  }

  Future<void> _delete() async {
    if (!await confirmDelete(context) || !mounted) return;
    final ok = await guarded(
      context,
      () => ref.read(tripRepositoryProvider).delete(_old!.id),
    );
    if (ok && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final vehicles = ref.watch(vehiclesProvider).value ?? const <Vehicle>[];
    final anchor = _vehicleId == null
        ? null
        : ref.watch(odometerProvider(_vehicleId!))?.anchor;
    final duration = _end.difference(_start);

    Widget time(String label, DateTime value, {required bool start}) =>
        Expanded(
          child: Semantics(
            button: true,
            child: InkWell(
              onTap: () => _pickTime(start: start),
              borderRadius: BorderRadius.circular(14),
              child: InputDecorator(
                decoration: InputDecoration(labelText: label),
                child: Text(_fmt.time(value)),
              ),
            ),
          ),
        );

    return FormPage(
      title: _old == null ? l.addTrip : l.editTrip,
      onSave: _save,
      onDelete: _old == null ? null : _delete,
      children: [
        NumberField(
          controller: _distance,
          label: l.distance,
          locale: _fmt.locale,
          suffix: _fmt.distanceUnit,
          required: true,
          decimals: true,
          large: true,
          min: .1,
          max: 5000,
          autofocus: _old == null,
        ),
        fieldGap,
        DateField(
          label: l.date,
          value: _start,
          format: _fmt,
          clearable: false,
          last: DateTime.now(),
          onChanged: (d) => _setDate(d!),
        ),
        fieldGap,
        Row(
          children: [
            time(l.startTime, _start, start: true),
            const SizedBox(width: 12),
            time(l.endTime, _end, start: false),
          ],
        ),
        if (duration > Duration.zero)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              [
                '${l.duration}: ${_fmt.duration(duration)}',
                if (_old != null) ...[
                  '${l.avgSpeed}: ${_fmt.speed(_old.distanceM / duration.inSeconds)}',
                  sourceLabel(l, MileageSource.parse(_old.source)),
                ],
              ].join(' · '),
              style: context.text.bodySmall,
            ),
          ),
        if (anchor != null && !_end.isAfter(anchor.recordedAt.toLocal()))
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Panel(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_rounded, color: context.colors.accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l.tripBeforeAnchor,
                      style: context.text.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 20),
        if (vehicles.length > 1 || _vehicleId == null) ...[
          ChoiceField<String?>(
            label: l.vehicle,
            value: vehicles.any((v) => v.id == _vehicleId) ? _vehicleId : null,
            options: [
              if (_vehicleId == null) null,
              for (final v in vehicles) v.id,
            ],
            labelOf: (id) => id == null
                ? l.statusRejected
                : vehicles.firstWhere((v) => v.id == id).displayName,
            onChanged: (id) => setState(() => _vehicleId = id),
          ),
          fieldGap,
        ],
        ChoiceField(
          label: l.category,
          value: _category,
          options: TripCategory.values,
          labelOf: (c) => tripCategoryLabel(l, c),
          onChanged: (c) => setState(() => _category = c),
        ),
        fieldGap,
        AppTextField(controller: _from, label: l.startPlace),
        fieldGap,
        AppTextField(controller: _to, label: l.endPlace),
        fieldGap,
        AppTextField(
          controller: _note,
          label: l.note,
          maxLines: 3,
          maxLength: 500,
        ),
      ],
    );
  }
}
