import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/expense_stats.dart';

String expenseLabel(AppLocalizations l, ExpenseCategory c) => switch (c) {
  ExpenseCategory.fuel => l.exFuel,
  ExpenseCategory.charging => l.exCharging,
  ExpenseCategory.insurance => l.exInsurance,
  ExpenseCategory.tax => l.exTax,
  ExpenseCategory.repair => l.exRepair,
  ExpenseCategory.inspection => l.exInspection,
  ExpenseCategory.parts => l.exParts,
  ExpenseCategory.tyres => l.exTyres,
  ExpenseCategory.tuv => l.exTuv,
  ExpenseCategory.parking => l.exParking,
  ExpenseCategory.toll => l.exToll,
  ExpenseCategory.wash => l.exWash,
  ExpenseCategory.financing => l.exFinancing,
  ExpenseCategory.leasing => l.exLeasing,
  ExpenseCategory.other => l.exOther,
};

IconData expenseIcon(ExpenseCategory c) => switch (c) {
  ExpenseCategory.fuel => Icons.local_gas_station_rounded,
  ExpenseCategory.charging => Icons.ev_station_rounded,
  ExpenseCategory.insurance => Icons.shield_rounded,
  ExpenseCategory.tax => Icons.account_balance_rounded,
  ExpenseCategory.repair => Icons.car_repair_rounded,
  ExpenseCategory.inspection => Icons.build_rounded,
  ExpenseCategory.parts => Icons.settings_rounded,
  ExpenseCategory.tyres => Icons.tire_repair_rounded,
  ExpenseCategory.tuv => Icons.verified_rounded,
  ExpenseCategory.parking => Icons.local_parking_rounded,
  ExpenseCategory.toll => Icons.toll_rounded,
  ExpenseCategory.wash => Icons.local_car_wash_rounded,
  ExpenseCategory.financing => Icons.payments_rounded,
  ExpenseCategory.leasing => Icons.description_rounded,
  ExpenseCategory.other => Icons.receipt_long_rounded,
};

String groupLabel(AppLocalizations l, ExpenseGroup g) => switch (g) {
  ExpenseGroup.energy => l.groupEnergy,
  ExpenseGroup.insurance => l.groupInsurance,
  ExpenseGroup.workshop => l.groupWorkshop,
  ExpenseGroup.onRoad => l.groupOnRoad,
  ExpenseGroup.finance => l.groupFinance,
  ExpenseGroup.other => l.catOther,
};

String recurrenceLabel(AppLocalizations l, Recurrence r) => switch (r) {
  Recurrence.none => l.recNone,
  Recurrence.monthly => l.recMonthly,
  Recurrence.quarterly => l.recQuarterly,
  Recurrence.yearly => l.recYearly,
};
