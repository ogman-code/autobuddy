import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/database/app_database.dart';
import '../../../core/format/formatters.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../expenses/data/expense_repository.dart';
import '../../garage/data/vehicle_repository.dart';
import '../../settings/data/settings_controller.dart';
import '../../trips/data/trip_repository.dart';
import '../domain/recap.dart';

/// Monats- oder Jahresrückblick des gewählten Fahrzeugs, als Bild teilbar.
class RecapScreen extends ConsumerStatefulWidget {
  const RecapScreen({super.key});

  @override
  ConsumerState<RecapScreen> createState() => _RecapScreenState();
}

class _RecapScreenState extends ConsumerState<RecapScreen> {
  final _card = GlobalKey();
  late final DateTime _now = ref.read(clockProvider)();
  late RecapPeriod _period = RecapPeriod.month(_now.year, _now.month);

  Future<void> _share() => guarded(context, () async {
    final boundary =
        _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final origin = boundary.localToGlobal(Offset.zero) & boundary.size;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(data!.buffer.asUint8List(), mimeType: 'image/png'),
        ],
        fileNameOverrides: ['autobuddy.png'],
        // Das iPad braucht einen Ankerpunkt für das Teilen-Menü.
        sharePositionOrigin: origin,
      ),
    );
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final fmt = ref.watch(formattersProvider);
    final vehicle = ref.watch(activeVehicleProvider).value;
    if (vehicle == null) {
      return AppScaffold(
        appBar: GlassAppBar(title: Text(l.recap)),
        body: const SkeletonList(heights: [56, 480]),
      );
    }
    final electric = vehicle.fuel == FuelType.electric;
    final recap = Recap.of(
      _period,
      trips: [
        for (final t in ref.watch(confirmedTripsProvider(vehicle.id)))
          (at: t.startedAt.toLocal(), distanceM: t.distanceM),
      ],
      costs: [
        for (final e in ref.watch(vehicleExpensesProvider(vehicle.id)))
          if (e.currency == fmt.currency) e.entry,
      ],
      consumption:
          ref
              .watch(
                electric
                    ? powerConsumptionProvider(vehicle.id)
                    : fuelConsumptionProvider(vehicle.id),
              )
              .value ??
          const [],
      now: _now,
    );
    final title = _period.isYear
        ? '${_period.year}'
        : fmt.monthYear(_period.start);
    final isCurrent = _period.contains(_now);

    return AppScaffold(
      appBar: GlassAppBar(
        title: Text(l.recap),
        actions: [
          if (!recap.isEmpty)
            BarButton(
              icon: Icons.ios_share_rounded,
              tooltip: l.share,
              primary: true,
              onPressed: _share,
            ),
        ],
      ),
      body: PageBody(
        children: [
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, label: Text(l.recapMonth)),
              ButtonSegment(value: true, label: Text(l.recapYear)),
            ],
            selected: {_period.isYear},
            onSelectionChanged: (s) => setState(
              () => _period = s.single
                  ? RecapPeriod.year(_period.year)
                  : RecapPeriod.month(
                      _period.year,
                      _period.year == _now.year ? _now.month : 12,
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              BarButton(
                icon: Icons.chevron_left_rounded,
                tooltip: l.recapPrevious,
                onPressed: () => setState(() => _period = _period.shift(-1)),
              ),
              Expanded(
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: context.text.titleLarge,
                ),
              ),
              BarButton(
                icon: Icons.chevron_right_rounded,
                tooltip: l.recapNext,
                onPressed: isCurrent
                    ? null
                    : () => setState(() => _period = _period.shift(1)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (recap.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 64),
              child: Text(
                l.recapEmpty,
                textAlign: TextAlign.center,
                style: context.text.bodyMedium!.copyWith(
                  color: context.colors.textMuted,
                ),
              ),
            )
          else
            RepaintBoundary(
              key: _card,
              child: RecapCard(
                recap: recap,
                title: title,
                isYear: _period.isYear,
                vehicle: vehicle,
                format: fmt,
                consumptionUnit: electric
                    ? 'kWh/100 km'
                    : vehicle.fuel == FuelType.cng
                    ? 'kg/100 km'
                    : 'l/100 km',
              ),
            ),
        ],
      ),
    );
  }
}

/// Die teilbare Karte. In beiden Designs gleich, weil sie die App verlässt.
/// Das Kennzeichen steht bewusst nicht darauf.
class RecapCard extends StatelessWidget {
  const RecapCard({
    super.key,
    required this.recap,
    required this.title,
    required this.isYear,
    required this.vehicle,
    required this.format,
    required this.consumptionUnit,
  });

  final Recap recap;
  final String title;
  final bool isYear;
  final Vehicle vehicle;
  final Formatters format;
  final String consumptionUnit;

  static const _earthM = 40075000;
  static const _white = Color(0xFFFFFFFF);
  static const _muted = Color(0xB3FFFFFF);

  String _percent(double v) =>
      '${v < 0 ? '−' : '+'}${format.decimal(v.abs() * 100, digits: 0)} %';

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final small = context.text.bodySmall!.copyWith(color: _muted);
    Widget fact(IconData icon, String label, String value, [String? extra]) =>
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Row(
            children: [
              IconBadge(icon, color: _white),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: small),
                    Text(
                      value,
                      style: context.text.titleMedium!.copyWith(color: _white),
                    ),
                    if (extra != null) Text(extra, style: small),
                  ],
                ),
              ),
            ],
          ),
        );

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF2563D9), Color(0xFF173A86), Color(0xFF0B1530)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${vehicle.displayName} · $title', style: small),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              format.odometer(recap.distanceM),
              style: AppTheme.figures.copyWith(
                fontSize: 56,
                letterSpacing: -1.5,
                color: _white,
              ),
            ),
          ),
          if (recap.distanceChange case final d?)
            Text(l.recapChange(_percent(d)), style: small)
          else if (isYear && recap.distanceM > 0)
            Text(
              l.recapEarth(
                format.decimal(recap.distanceM / _earthM * 100, digits: 0),
              ),
              style: small,
            ),
          if (recap.trips > 0) ...[
            const SizedBox(height: 20),
            ExcludeSemantics(
              child: SizedBox(height: 72, child: _Bars(recap.bars)),
            ),
            const SizedBox(height: 4),
            fact(
              Icons.route_rounded,
              l.navTrips,
              l.tripCount(recap.trips),
              '${l.recapLongest}: ${format.distance(recap.longestM)}',
            ),
            fact(
              Icons.event_rounded,
              l.recapWeekday,
              format.weekdayName(recap.busiestWeekday!),
            ),
          ],
          if (recap.costMinor > 0)
            fact(
              Icons.receipt_long_rounded,
              l.navCosts,
              format.money(recap.costMinor),
            ),
          if (recap.consumption case final c?)
            fact(
              Icons.eco_rounded,
              l.recapConsumption,
              '${format.decimal(c)} $consumptionUnit',
              recap.consumptionChange == null
                  ? null
                  : l.recapChange(_percent(recap.consumptionChange!)),
            ),
          const SizedBox(height: 24),
          Text(
            'AutoBuddy',
            style: context.text.labelLarge!.copyWith(color: _white),
          ),
        ],
      ),
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars(this.values);
  final List<int> values;

  @override
  Widget build(BuildContext context) {
    final top = math.max(1, values.reduce(math.max));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final v in values)
          Expanded(
            child: Container(
              height: 4 + 68 * v / top,
              margin: EdgeInsets.symmetric(
                horizontal: values.length > 12 ? 1.5 : 4,
              ),
              decoration: BoxDecoration(
                color: Color(v == 0 ? 0x33FFFFFF : 0xFFFFFFFF),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
      ],
    );
  }
}
