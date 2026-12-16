import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../l10n/app_localizations.dart';
import '../../documents/data/document_repository.dart';
import '../../maintenance/data/maintenance_repository.dart';
import '../../maintenance/domain/maintenance_schedule.dart';
import '../../maintenance/presentation/maintenance_labels.dart';
import '../../mileage/domain/odometer_calculator.dart';
import '../../mileage/presentation/odometer_sheet.dart';
import '../../settings/data/settings_controller.dart';
import '../data/vehicle_repository.dart';
import 'vehicle_image.dart';

String fuelLabel(AppLocalizations l, FuelType f) => switch (f) {
  FuelType.petrol => l.fuelPetrol,
  FuelType.diesel => l.fuelDiesel,
  FuelType.hybrid => l.fuelHybrid,
  FuelType.phev => l.fuelPhev,
  FuelType.electric => l.fuelElectric,
  FuelType.lpg => l.fuelLpg,
  FuelType.cng => l.fuelCng,
};

String sourceLabel(AppLocalizations l, MileageSource s) => switch (s) {
  MileageSource.manual => l.sourceManual,
  MileageSource.ocr => l.sourceOcr,
  MileageSource.gps => l.sourceGps,
  MileageSource.obd => l.sourceObd,
  MileageSource.manufacturer => l.sourceManufacturer,
};

class GarageScreen extends ConsumerWidget {
  const GarageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final active = ref.watch(activeVehicleProvider).value?.id;
    return AppScaffold(
      appBar: GlassAppBar(
        large: true,
        title: Text(l.navGarage),
        actions: [
          BarButton(
            icon: Icons.add_rounded,
            primary: true,
            tooltip: l.addVehicle,
            onPressed: () => context.push('/vehicle/new'),
          ),
        ],
      ),
      body: switch (ref.watch(vehiclesProvider)) {
        AsyncData(:final value) when value.isEmpty => EmptyState(
          icon: Icons.garage_rounded,
          title: l.garageEmptyTitle,
          body: l.garageEmptyBody,
          action: FilledButton(
            onPressed: () => context.push('/vehicle/new'),
            child: Text(l.addVehicle),
          ),
        ),
        AsyncData(:final value) => PageBody(
          children: [
            for (final v in value)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _VehicleCard(vehicle: v, active: v.id == active),
              ),
          ],
        ),
        AsyncError() => ErrorState(
          onRetry: () => ref.invalidate(vehiclesProvider),
        ),
        _ => const SkeletonList(heights: [120, 120]),
      },
    );
  }
}

class _VehicleCard extends ConsumerWidget {
  const _VehicleCard({required this.vehicle, required this.active});
  final Vehicle vehicle;
  final bool active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.colors;
    final fmt = ref.watch(formattersProvider);
    final odo = ref.watch(odometerProvider(vehicle.id));
    final urgent = ref
        .watch(vehicleTasksProvider(vehicle.id))
        .where(
          (t) =>
              t.due.status == DueStatus.soon ||
              t.due.status == DueStatus.overdue,
        )
        .firstOrNull;
    return Panel(
      padding: EdgeInsets.zero,
      onTap: () => context.push('/vehicle/${vehicle.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(aspectRatio: 1.9, child: VehicleImage(vehicle: vehicle)),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(vehicle.displayName, style: context.text.titleLarge),
                const SizedBox(height: 2),
                Text(
                  [
                    fuelLabel(l, vehicle.fuel),
                    if (vehicle.modelYear != null) '${vehicle.modelYear}',
                    ?vehicle.plate,
                  ].join(' · '),
                  style: context.text.bodySmall,
                ),
                const SizedBox(height: 12),
                Text(
                  odo == null ? '–' : fmt.odometer(odo.estimatedM),
                  style: AppTheme.figures.copyWith(fontSize: 26, color: c.text),
                ),
                if (urgent != null) ...[
                  const SizedBox(height: 10),
                  StatusTag(
                    icon: statusIcon(urgent.due.status),
                    color: statusColor(c, urgent.due.status),
                    label:
                        '${urgent.task.label(l)}: ${dueText(l, fmt, urgent.due)}',
                  ),
                ],
                if (active) ...[
                  const SizedBox(height: 10),
                  StatusTag(
                    icon: Icons.radio_button_checked_rounded,
                    color: c.accent,
                    label: l.activeVehicle,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class VehicleDetailScreen extends ConsumerWidget {
  const VehicleDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final vehicle = ref.watch(vehicleByIdProvider(id)).value;
    if (vehicle == null) {
      return AppScaffold(appBar: GlassAppBar(), body: const SkeletonList());
    }
    final fmt = ref.watch(formattersProvider);
    final odo = ref.watch(odometerProvider(id));
    final active = ref.watch(activeVehicleProvider).value?.id == id;
    final readings = ref.watch(readingsProvider(id)).value ?? const [];
    final documents = ref.watch(documentsProvider(id)).value?.length ?? 0;

    Widget row(String label, String? value) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: context.text.bodyMedium!.copyWith(
                color: context.colors.textMuted,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Text(value ?? l.noValue, textAlign: TextAlign.end),
          ),
        ],
      ),
    );

    return AppScaffold(
      appBar: GlassAppBar(
        title: Text(vehicle.displayName),
        actions: [
          BarButton(
            icon: Icons.edit_rounded,
            tooltip: l.editVehicle,
            onPressed: () => context.push('/vehicle/$id/edit'),
          ),
        ],
      ),
      body: PageBody(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppTheme.radius),
              child: AspectRatio(
                aspectRatio: 1.9,
                child: VehicleImage(vehicle: vehicle),
              ),
            ),
          ),
          Panel(
            onTap: () => showOdometerSheet(context, id),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(l.odometer, style: context.text.bodySmall),
                    ),
                    Icon(
                      Icons.edit_rounded,
                      size: 18,
                      color: context.colors.accent,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  odo == null ? '–' : fmt.odometer(odo.estimatedM),
                  style: AppTheme.figures.copyWith(
                    fontSize: 36,
                    color: context.colors.text,
                  ),
                ),
                if (odo != null)
                  Text(
                    odo.isEstimated
                        ? '${l.odometerEstimated} · ${l.odometerSince(fmt.distance(odo.sinceAnchorM), fmt.date(odo.anchor.recordedAt))}'
                        : '${l.odometerConfirmed} · ${fmt.date(odo.anchor.recordedAt)}',
                    style: context.text.bodySmall,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PanelGroup(
            children: [
              ListTile(
                leading: const IconBadge(Icons.build_rounded),
                title: Text(l.maintenance),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/vehicle/$id/maintenance'),
              ),
              ListTile(
                leading: const IconBadge(Icons.folder_rounded),
                title: Text(l.documents),
                subtitle: Text(
                  documents == 0
                      ? l.documentsHint
                      : l.documentsCount(documents),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/vehicle/$id/documents'),
              ),
              if (!active)
                ListTile(
                  leading: const IconBadge(Icons.radio_button_off_rounded),
                  title: Text(l.selectVehicle),
                  onTap: () =>
                      ref.read(settingsProvider.notifier).selectVehicle(id),
                ),
            ],
          ),
          SectionTitle(l.sectionBasics),
          PanelGroup(
            children: [
              row(l.modelYear, vehicle.modelYear?.toString()),
              row(
                l.firstRegistration,
                vehicle.firstRegistration == null
                    ? null
                    : fmt.date(vehicle.firstRegistration!),
              ),
              row(l.plate, vehicle.plate),
              row(l.vin, vehicle.vin),
              row(l.vehicleColor, vehicle.color),
            ],
          ),
          SectionTitle(l.sectionTech),
          PanelGroup(
            children: [
              row(l.fuelType, fuelLabel(l, vehicle.fuel)),
              row(l.engine, vehicle.engine),
              row(
                l.power,
                vehicle.powerKw == null
                    ? null
                    : '${vehicle.powerKw} kW (${kwToPs(vehicle.powerKw!)} PS)',
              ),
            ],
          ),
          SectionTitle(l.sectionPurchase),
          PanelGroup(
            children: [
              row(
                l.purchaseDate,
                vehicle.purchaseDate == null
                    ? null
                    : fmt.date(vehicle.purchaseDate!),
              ),
              row(
                l.purchasePrice,
                vehicle.purchasePriceMinor == null
                    ? null
                    : fmt.money(vehicle.purchasePriceMinor!),
              ),
            ],
          ),
          if (readings.isNotEmpty) ...[
            SectionTitle(l.odometerHistory),
            PanelGroup(
              children: [
                for (final r in readings)
                  ListTile(
                    title: Text(
                      fmt.odometer(r.readingM),
                      style: context.text.titleMedium,
                    ),
                    subtitle: Text(
                      [
                        fmt.date(r.recordedAt),
                        sourceLabel(l, MileageSource.parse(r.source)),
                        if (r.previousEstimateM case final p?
                            when p != r.readingM)
                          l.odometerDeviation(
                            '${r.readingM > p ? '+' : '−'}'
                            '${fmt.distance((r.readingM - p).abs())}',
                          ),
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

int kwToPs(int kw) => (kw * 1.35962).round();
