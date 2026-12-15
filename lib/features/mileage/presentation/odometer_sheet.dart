import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/form_fields.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../settings/data/settings_controller.dart';

/// Tachostand eingeben oder korrigieren.
Future<void> showOdometerSheet(BuildContext context, String vehicleId) =>
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _OdometerSheet(vehicleId: vehicleId),
    );

class _OdometerSheet extends ConsumerStatefulWidget {
  const _OdometerSheet({required this.vehicleId});
  final String vehicleId;

  @override
  ConsumerState<_OdometerSheet> createState() => _OdometerSheetState();
}

class _OdometerSheetState extends ConsumerState<_OdometerSheet> {
  final _form = GlobalKey<FormState>();
  final _value = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    final fmt = ref.read(formattersProvider);
    final meters = fmt.parseDistance(_value.text)!;
    final anchor = ref.read(odometerProvider(widget.vehicleId))?.anchor;
    if (anchor != null && meters < anchor.readingM) {
      final ok = await confirm(
        context,
        title: context.l.correctOdometer,
        body: context.l.odometerLower(fmt.odometer(anchor.readingM)),
        action: context.l.save,
        destructive: false,
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    final ok = await guarded(
      context,
      () => ref
          .read(vehicleRepositoryProvider)
          .addReading(widget.vehicleId, meters),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final fmt = ref.watch(formattersProvider);
    final odo = ref.watch(odometerProvider(widget.vehicleId));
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
            Text(l.correctOdometer, style: context.text.titleLarge),
            const SizedBox(height: 6),
            Text(l.correctOdometerBody, style: context.text.bodySmall),
            const SizedBox(height: 18),
            NumberField(
              controller: _value,
              label: l.odometer,
              locale: fmt.locale,
              suffix: fmt.distanceUnit,
              required: true,
              autofocus: true,
              large: true,
              max: 5000000,
            ),
            if (odo != null) ...[
              const SizedBox(height: 14),
              Text(
                '${l.odometerEstimated}: ${fmt.odometer(odo.estimatedM)}\n'
                '${l.odometerSince(fmt.distance(odo.sinceAnchorM), fmt.date(odo.anchor.recordedAt))}',
                style: context.text.bodyMedium,
              ),
              const SizedBox(height: 6),
              Text(l.odometerLimits, style: context.text.bodySmall),
            ],
            const SizedBox(height: 20),
            FilledButton(onPressed: _busy ? null : _save, child: Text(l.save)),
          ],
        ),
      ),
    );
  }
}
