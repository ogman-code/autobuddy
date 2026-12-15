import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/maintenance_schedule.dart';

String maintenanceLabel(AppLocalizations l, MaintenanceType t) => switch (t) {
  MaintenanceType.oil => l.mtOil,
  MaintenanceType.oilFilter => l.mtOilFilter,
  MaintenanceType.airFilter => l.mtAirFilter,
  MaintenanceType.cabinFilter => l.mtCabinFilter,
  MaintenanceType.brakePads => l.mtBrakePads,
  MaintenanceType.brakeDiscs => l.mtBrakeDiscs,
  MaintenanceType.brakeFluid => l.mtBrakeFluid,
  MaintenanceType.timingBelt => l.mtTimingBelt,
  MaintenanceType.timingChain => l.mtTimingChain,
  MaintenanceType.sparkPlugs => l.mtSparkPlugs,
  MaintenanceType.gearboxOil => l.mtGearboxOil,
  MaintenanceType.coolant => l.mtCoolant,
  MaintenanceType.battery => l.mtBattery,
  MaintenanceType.tyreChange => l.mtTyreChange,
  MaintenanceType.tyreTread => l.mtTyreTread,
  MaintenanceType.aircon => l.mtAircon,
  MaintenanceType.inspection => l.mtInspection,
  MaintenanceType.tuv => l.mtTuv,
  MaintenanceType.custom => l.mtCustom,
};

IconData maintenanceIcon(MaintenanceType t) => switch (t) {
  MaintenanceType.oil ||
  MaintenanceType.oilFilter ||
  MaintenanceType.gearboxOil => Icons.oil_barrel_rounded,
  MaintenanceType.airFilter || MaintenanceType.cabinFilter => Icons.air_rounded,
  MaintenanceType.brakePads ||
  MaintenanceType.brakeDiscs ||
  MaintenanceType.brakeFluid => Icons.trip_origin_rounded,
  MaintenanceType.timingBelt ||
  MaintenanceType.timingChain => Icons.settings_rounded,
  MaintenanceType.sparkPlugs => Icons.bolt_rounded,
  MaintenanceType.coolant => Icons.water_drop_rounded,
  MaintenanceType.battery => Icons.battery_charging_full_rounded,
  MaintenanceType.tyreChange ||
  MaintenanceType.tyreTread => Icons.tire_repair_rounded,
  MaintenanceType.aircon => Icons.ac_unit_rounded,
  MaintenanceType.inspection => Icons.build_rounded,
  MaintenanceType.tuv => Icons.verified_rounded,
  MaintenanceType.custom => Icons.checklist_rounded,
};

extension TaskLabel on MaintenanceTask {
  String label(AppLocalizations l) =>
      title ?? maintenanceLabel(l, MaintenanceType.parse(type));
}

String statusLabel(AppLocalizations l, DueStatus s) => switch (s) {
  DueStatus.ok => l.statusOk,
  DueStatus.soon => l.statusSoon,
  DueStatus.overdue => l.statusOverdue,
  DueStatus.unplanned => l.statusUnplanned,
};

IconData statusIcon(DueStatus s) => switch (s) {
  DueStatus.ok => Icons.check_circle_rounded,
  DueStatus.soon => Icons.schedule_rounded,
  DueStatus.overdue => Icons.error_rounded,
  DueStatus.unplanned => Icons.help_rounded,
};

Color statusColor(AppColors c, DueStatus s) => switch (s) {
  DueStatus.ok => c.good,
  DueStatus.soon => c.warning,
  DueStatus.overdue => c.critical,
  DueStatus.unplanned => c.textMuted,
};

/// Kurztext zur Fälligkeit, z. B. „noch 13.000 km · am 01.05.2027“.
String dueText(AppLocalizations l, Formatters f, MaintenanceDue d) {
  final parts = [
    if (d.metersLeft case final m?)
      m > 0 ? l.dueIn(f.odometer(m)) : l.overdueBy(f.odometer(-m))
    else if (d.dueAtM case final m?)
      l.dueAt(f.odometer(m)),
    if (d.daysLeft case final days?)
      days < 0
          ? l.overdueBy(l.daysCount(-days))
          : days <= 60
          ? (days == 0 ? l.today : l.dueIn(l.daysCount(days)))
          : l.dueOn(f.date(d.dueDate!)),
  ];
  return parts.isEmpty ? l.statusUnplanned : parts.join(' · ');
}
