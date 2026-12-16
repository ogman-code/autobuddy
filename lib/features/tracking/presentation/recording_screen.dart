import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../detection/data/trip_detector.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../notifications/data/notification_service.dart';
import '../../settings/data/settings_controller.dart';
import '../data/location_source.dart';
import '../data/trip_recorder.dart';
import '../domain/tracking_state_machine.dart';

class RecordingScreen extends ConsumerStatefulWidget {
  const RecordingScreen({super.key});

  @override
  ConsumerState<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends ConsumerState<RecordingScreen> {
  LocationAccess? _access;
  bool _busy = false;
  Timer? _second;

  @override
  void initState() {
    super.initState();
    _second = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && ref.read(tripRecorderProvider).isActive) setState(() {});
    });
  }

  @override
  void dispose() {
    _second?.cancel();
    super.dispose();
  }

  Future<void> _start(String vehicleId) async {
    final l = context.l;
    setState(() => _busy = true);
    try {
      final source = ref.read(locationSourceProvider);
      var access = await source.check();
      if (access == LocationAccess.denied) access = await source.request();
      if (!mounted) return;
      setState(() => _access = access);
      if (access != LocationAccess.granted) return;
      // Android zeigt die laufende Aufzeichnung in der Statusleiste. Eine
      // Ablehnung verhindert die Aufzeichnung nicht.
      final notifications = ref.read(notificationServiceProvider);
      if (!await notifications.isAllowed()) {
        await notifications.requestPermission();
      }
      await ref
          .read(tripRecorderProvider.notifier)
          .start(
            vehicleId: vehicleId,
            notificationTitle: l.recordingNotifTitle,
            notificationText: l.recordingNotifBody,
          );
      unawaited(HapticFeedback.mediumImpact());
    } catch (_) {
      if (mounted) showMessage(context, l.errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.colors;
    final fmt = ref.watch(formattersProvider);
    final rec = ref.watch(tripRecorderProvider);
    final vehicle = rec.vehicleId == null
        ? ref.watch(activeVehicleProvider).value
        : ref.watch(vehicleByIdProvider(rec.vehicleId!)).value;

    ref.listen(tripRecorderProvider, (previous, next) {
      if (previous?.isActive != true || next.outcome == null) return;
      unawaited(HapticFeedback.mediumImpact());
      showMessage(context, switch (next.outcome!) {
        RecordingOutcome.saved => l.recordingSaved(
          fmt.distance(next.distanceM),
        ),
        RecordingOutcome.tooShort => l.recordingTooShort,
        RecordingOutcome.interrupted => l.recordingInterrupted,
      });
      if (context.canPop()) context.pop();
    });

    final elapsed = rec.startedAt == null
        ? Duration.zero
        : ref.read(clockProvider)().difference(rec.startedAt!);
    final (icon, label, color) = !rec.isActive
        ? (null, null, null)
        : !rec.hasFix
        ? (Icons.gps_not_fixed_rounded, l.recordingWaiting, c.warning)
        : rec.tracking == TrackingState.paused
        ? (Icons.pause_circle_rounded, l.recordingPaused, c.textMuted)
        : (Icons.radio_button_checked_rounded, l.recordingActive, c.good);

    return AppScaffold(
      appBar: GlassAppBar(title: Text(l.recordingTitle)),
      body: PageBody(
        children: [
          if (vehicle != null)
            Text(
              vehicle.displayName,
              textAlign: TextAlign.center,
              style: context.text.titleMedium!.copyWith(color: c.textMuted),
            ),
          const SizedBox(height: 24),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 290),
              child: AspectRatio(
                aspectRatio: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c.glass,
                    border: Border.all(
                      color: rec.isActive ? (color ?? c.accent) : c.line,
                      width: 8,
                    ),
                    boxShadow: [
                      if (rec.isActive)
                        BoxShadow(
                          color: (color ?? c.accent).withValues(alpha: .28),
                          blurRadius: 48,
                        ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(40),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            fmt.distance(rec.isActive ? rec.distanceM : 0),
                            style: AppTheme.figures.copyWith(
                              fontSize: 60,
                              letterSpacing: -1.5,
                              color: rec.isActive ? c.text : c.textMuted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            fmt.duration(
                              elapsed.isNegative ? Duration.zero : elapsed,
                            ),
                            style: AppTheme.figures.copyWith(
                              fontSize: 24,
                              color: c.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (icon != null)
            Center(
              child: Semantics(
                liveRegion: true,
                child: StatusTag(icon: icon, label: label!, color: color!),
              ),
            ),
          const SizedBox(height: 28),
          if (rec.isActive)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(64),
                backgroundColor: c.critical,
              ),
              icon: const Icon(Icons.stop_rounded),
              label: Text(l.recordingStop),
              onPressed: () => ref.read(tripRecorderProvider.notifier).stop(),
            )
          else
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(64),
              ),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(l.recordingStart),
              onPressed: _busy || vehicle == null
                  ? null
                  : () => _start(vehicle.id),
            ),
          const SizedBox(height: 20),
          if (_access != null && _access != LocationAccess.granted) ...[
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatusTag(
                    icon: Icons.location_off_rounded,
                    label: _access == LocationAccess.serviceOff
                        ? l.locationServiceOff
                        : l.locationDenied,
                    color: c.warning,
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    children: [
                      TextButton(
                        onPressed: () => ref
                            .read(locationSourceProvider)
                            .openSettings(_access!),
                        child: Text(l.openSettings),
                      ),
                      TextButton(
                        onPressed: () => context.push('/trip/new'),
                        child: Text(l.addTrip),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          Text(l.recordingHint, style: context.text.bodySmall),
          if (!ref.watch(settingsProvider.select((s) => s.autoDetect))) ...[
            const SizedBox(height: 10),
            Text(l.locationRationale, style: context.text.bodySmall),
          ],
          if (!ref.watch(tripDetectorProvider).isSupported) ...[
            const SizedBox(height: 10),
            Text(l.autoDetectionInfo, style: context.text.bodySmall),
          ],
        ],
      ),
    );
  }
}
