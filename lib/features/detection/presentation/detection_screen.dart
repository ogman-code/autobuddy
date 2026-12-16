import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../notifications/data/notification_service.dart';
import '../../settings/data/settings_controller.dart';
import '../../tracking/data/location_source.dart';
import '../data/trip_detector.dart';

class DetectionScreen extends ConsumerStatefulWidget {
  const DetectionScreen({super.key});

  @override
  ConsumerState<DetectionScreen> createState() => _DetectionScreenState();
}

class _DetectionScreenState extends ConsumerState<DetectionScreen> {
  DetectionStatus? _status;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Nach der Systemabfrage oder aus den Einstellungen zurück.
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    _refresh();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final s = await ref.read(tripDetectorProvider).status();
      if (mounted) setState(() => _status = s);
    } catch (_) {}
  }

  Future<void> _toggle(bool on) => guarded(context, () async {
    await ref.read(settingsProvider.notifier).setAutoDetect(on);
    if (!on) return;
    final notifications = ref.read(notificationServiceProvider);
    if (!await notifications.isAllowed()) {
      await notifications.requestPermission();
    }
    await ref.read(tripDetectorProvider).requestPermission();
    await _refresh();
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.colors;
    final on = ref.watch(settingsProvider.select((s) => s.autoDetect));
    final s = _status;
    final ready = s?.access == DetectionAccess.always && s!.precise;
    return AppScaffold(
      appBar: GlassAppBar(title: Text(l.trackingStatus)),
      body: PageBody(
        children: [
          PanelGroup(
            children: [
              SwitchListTile.adaptive(
                title: Text(l.autoDetect),
                value: on,
                onChanged: _toggle,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (on && s != null)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StatusTag(
                    icon: ready
                        ? Icons.check_circle_rounded
                        : Icons.location_off_rounded,
                    label: ready ? l.autoDetectReady : l.autoDetectNeedsAlways,
                    color: ready ? c.good : c.warning,
                  ),
                  if (!ready) ...[
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () => ref
                          .read(locationSourceProvider)
                          .openSettings(LocationAccess.deniedForever),
                      child: Text(l.openSettings),
                    ),
                  ],
                ],
              ),
            ),
          for (final (icon, text) in [
            (Icons.route_rounded, l.autoDetectHow),
            (Icons.help_rounded, l.autoDetectConfirm),
            (Icons.lock_rounded, l.autoDetectPrivacy),
            (Icons.battery_charging_full_rounded, l.autoDetectBattery),
          ])
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 20, 4, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconBadge(icon),
                  const SizedBox(width: 14),
                  Expanded(child: Text(text)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
