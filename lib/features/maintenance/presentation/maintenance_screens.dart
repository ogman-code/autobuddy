import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/form_fields.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../settings/data/settings_controller.dart';
import '../data/maintenance_repository.dart';
import '../domain/maintenance_schedule.dart';
import 'maintenance_labels.dart';

class MaintenanceScreen extends ConsumerWidget {
  const MaintenanceScreen({super.key, required this.vehicleId});
  final String vehicleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.colors;
    final fmt = ref.watch(formattersProvider);
    final tasks = ref.watch(vehicleTasksProvider(vehicleId));
    final records =
        ref.watch(maintenanceRecordsProvider(vehicleId)).value ?? const [];
    void add() => context.push('/maintenance/new?vehicle=$vehicleId');

    return Scaffold(
      appBar: AppBar(
        title: Text(l.maintenance),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: l.addTask,
            onPressed: add,
          ),
        ],
      ),
      body: tasks.isEmpty && records.isEmpty
          ? EmptyState(
              icon: Icons.build_rounded,
              title: l.maintenance,
              body: l.maintenanceEmpty,
              action: FilledButton(onPressed: add, child: Text(l.addTask)),
            )
          : PageBody(
              children: [
                for (final t in tasks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Panel(
                      onTap: () => context.push('/maintenance/${t.task.id}'),
                      padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(maintenanceIcon(t.type), color: c.textMuted),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  t.task.label(l),
                                  style: context.text.titleMedium,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          StatusTag(
                            icon: statusIcon(t.due.status),
                            label:
                                t.due.status == DueStatus.unplanned ||
                                    t.due.status == DueStatus.overdue
                                ? dueText(l, fmt, t.due)
                                : '${statusLabel(l, t.due.status)} · ${dueText(l, fmt, t.due)}',
                            color: statusColor(c, t.due.status),
                          ),
                          if (t.due.progress case final p?)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(0, 12, 8, 4),
                              child: ExcludeSemantics(
                                child: LinearProgressIndicator(
                                  value: p,
                                  minHeight: 6,
                                  borderRadius: BorderRadius.circular(3),
                                  color: t.due.status == DueStatus.ok
                                      ? c.accent
                                      : statusColor(c, t.due.status),
                                  backgroundColor: c.line,
                                ),
                              ),
                            ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () => showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                useSafeArea: true,
                                builder: (_) => _CompleteSheet(task: t.task),
                              ),
                              child: Text(l.markDone),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (records.isNotEmpty) ...[
                  SectionTitle(l.serviceHistory),
                  PanelGroup(
                    children: [
                      for (final r in records)
                        ListTile(
                          leading: Icon(
                            maintenanceIcon(MaintenanceType.parse(r.type)),
                            color: c.textMuted,
                          ),
                          title: Text(
                            r.title ??
                                maintenanceLabel(
                                  l,
                                  MaintenanceType.parse(r.type),
                                ),
                          ),
                          subtitle: Text(
                            [
                              fmt.date(r.doneAt),
                              if (r.odometerM != null)
                                fmt.odometer(r.odometerM!),
                              ?r.note,
                            ].join(' · '),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }
}

class MaintenanceFormScreen extends ConsumerStatefulWidget {
  const MaintenanceFormScreen({super.key, required this.vehicleId, this.task});
  final String vehicleId;
  final MaintenanceTask? task;

  @override
  ConsumerState<MaintenanceFormScreen> createState() => _TaskFormState();
}

class _TaskFormState extends ConsumerState<MaintenanceFormScreen> {
  late final MaintenanceTask? _old = widget.task;
  late final Formatters _fmt = ref.read(formattersProvider);

  late final _title = TextEditingController(text: _old?.title);
  late final _months = TextEditingController(
    text: _old?.intervalMonths?.toString(),
  );
  late final _interval = TextEditingController(
    text: _old?.intervalM == null ? null : _fmt.distanceInput(_old!.intervalM!),
  );
  late final _lastKm = TextEditingController(
    text: _old?.lastDoneM == null ? null : _fmt.distanceInput(_old!.lastDoneM!),
  );
  late MaintenanceType _type = _old == null
      ? MaintenanceType.oil
      : MaintenanceType.parse(_old.type);
  late DateTime? _fixed = _old?.fixedDueDate;
  late DateTime? _last = _old?.lastDoneAt;

  @override
  void dispose() {
    for (final c in [_title, _months, _interval, _lastKm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final l = context.l;
    final plan = MaintenancePlan(
      intervalMonths: int.tryParse(_months.text.trim()),
      intervalM: _fmt.parseDistance(_interval.text),
      fixedDueDate: _fixed,
      lastDoneAt: _last,
      lastDoneM: _fmt.parseDistance(_lastKm.text),
    );
    if (plan.intervalMonths == null &&
        plan.intervalM == null &&
        plan.fixedDueDate == null) {
      return showMessage(context, l.taskNeedsPlan);
    }
    if ((plan.intervalM != null && plan.lastDoneM == null) ||
        (plan.intervalMonths != null &&
            plan.lastDoneAt == null &&
            plan.fixedDueDate == null)) {
      return showMessage(context, l.intervalNeedsLast);
    }
    final ok = await guarded(
      context,
      () => ref
          .read(maintenanceRepositoryProvider)
          .save(
            id: _old?.id,
            vehicleId: widget.vehicleId,
            type: _type,
            title: _type == MaintenanceType.custom ? _title.value0 : null,
            plan: plan,
          ),
    );
    if (ok && mounted) context.pop();
  }

  Future<void> _delete() async {
    if (!await confirmDelete(context) || !mounted) return;
    final ok = await guarded(
      context,
      () => ref.read(maintenanceRepositoryProvider).delete(_old!.id),
    );
    if (ok && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return FormPage(
      title: _old == null ? l.addTask : l.editTask,
      onSave: _save,
      onDelete: _old == null ? null : _delete,
      children: [
        ChoiceField(
          label: l.taskType,
          value: _type,
          options: MaintenanceType.values,
          labelOf: (t) => maintenanceLabel(l, t),
          onChanged: (t) => setState(() => _type = t),
        ),
        if (_type == MaintenanceType.custom) ...[
          fieldGap,
          AppTextField(
            controller: _title,
            label: l.taskTitle,
            required: true,
            maxLength: 60,
          ),
        ],
        const SizedBox(height: 20),
        DateField(
          label: l.fixedDueDate,
          value: _fixed,
          format: _fmt,
          onChanged: (d) => setState(() => _fixed = d),
        ),
        if (_type != MaintenanceType.tuv) ...[
          fieldGap,
          NumberField(
            controller: _interval,
            label: l.intervalKm,
            locale: _fmt.locale,
            suffix: _fmt.distanceUnit,
            min: 1,
            max: 1000000,
          ),
          fieldGap,
          TextFormField(
            controller: _months,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            decoration: InputDecoration(labelText: l.intervalMonths),
            validator: (v) => v == null || v.isEmpty || int.parse(v) > 0
                ? null
                : l.invalidNumber,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 20),
            child: Text(l.intervalHint, style: context.text.bodySmall),
          ),
          DateField(
            label: l.lastDoneDate,
            value: _last,
            format: _fmt,
            last: DateTime.now(),
            onChanged: (d) => setState(() => _last = d),
          ),
          fieldGap,
          NumberField(
            controller: _lastKm,
            label: l.lastDoneKm,
            locale: _fmt.locale,
            suffix: _fmt.distanceUnit,
            max: 5000000,
          ),
        ],
      ],
    );
  }
}

class _CompleteSheet extends ConsumerStatefulWidget {
  const _CompleteSheet({required this.task});
  final MaintenanceTask task;

  @override
  ConsumerState<_CompleteSheet> createState() => _CompleteSheetState();
}

class _CompleteSheetState extends ConsumerState<_CompleteSheet> {
  final _form = GlobalKey<FormState>();
  late final Formatters _fmt = ref.read(formattersProvider);
  late final _km = TextEditingController(
    text: switch (ref.read(odometerProvider(widget.task.vehicleId))) {
      final o? => _fmt.distanceInput(o.estimatedM),
      _ => null,
    },
  );
  final _cost = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = dateOnly(DateTime.now());
  DateTime? _next;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_km, _cost, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final ok = await guarded(
      context,
      () => ref
          .read(maintenanceRepositoryProvider)
          .complete(
            widget.task,
            doneAt: _date,
            odometerM: _fmt.parseDistance(_km.text),
            nextFixedDate: _next,
            costMinor: _fmt.parseMoney(_cost.text),
            currency: _fmt.currency,
            note: _note.value0,
          ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final hasInterval =
        widget.task.intervalM != null || widget.task.intervalMonths != null;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.task.label(l), style: context.text.titleLarge),
            const SizedBox(height: 16),
            DateField(
              label: l.doneOn,
              value: _date,
              format: _fmt,
              clearable: false,
              last: DateTime.now(),
              onChanged: (d) => setState(() => _date = d!),
            ),
            fieldGap,
            NumberField(
              controller: _km,
              label: l.odometer,
              locale: _fmt.locale,
              suffix: _fmt.distanceUnit,
              required: widget.task.intervalM != null,
              max: 5000000,
            ),
            fieldGap,
            NumberField(
              controller: _cost,
              label: l.cost,
              locale: _fmt.locale,
              suffix: _fmt.currency,
              decimals: true,
              max: 10000000,
            ),
            if (!hasInterval) ...[
              fieldGap,
              DateField(
                label: l.nextDueDate,
                value: _next,
                format: _fmt,
                first: DateTime.now(),
                onChanged: (d) => setState(() => _next = d),
              ),
            ],
            fieldGap,
            AppTextField(controller: _note, label: l.note, maxLength: 300),
            const SizedBox(height: 20),
            FilledButton(onPressed: _busy ? null : _save, child: Text(l.save)),
          ],
        ),
      ),
    );
  }
}
