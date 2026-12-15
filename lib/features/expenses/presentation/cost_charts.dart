import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../domain/expense_stats.dart';
import 'expense_labels.dart';

TextStyle _axis(BuildContext context) =>
    context.text.bodySmall!.copyWith(fontSize: 12);

Duration _motion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : const Duration(milliseconds: 350);

/// Runde Skala: 0 bis zum nächsten „schönen“ Wert in vier Schritten.
double _niceInterval(double max) {
  if (max <= 0) return 1;
  final raw = max / 4;
  final magnitude = math
      .pow(10, (math.log(raw) / math.ln10).floor())
      .toDouble();
  for (final f in [1, 2, 2.5, 5, 10]) {
    if (raw <= f * magnitude) return f * magnitude;
  }
  return 10 * magnitude;
}

/// Kosten je Monat. Antippen zeigt den genauen Betrag.
class MonthlyCostChart extends StatelessWidget {
  const MonthlyCostChart({super.key, required this.data, required this.format});
  final Map<MonthKey, int> data;
  final Formatters format;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final months = data.keys.toList();
    final values = data.values.toList();
    final interval = _niceInterval(values.reduce(math.max).toDouble());
    return Semantics(
      label: [
        for (final e in data.entries)
          '${format.monthYear(e.key.start)}: ${format.money(e.value)}',
      ].join(', '),
      excludeSemantics: true,
      child: SizedBox(
        height: 200,
        child: BarChart(
          duration: _motion(context),
          BarChartData(
            maxY: interval * 4,
            alignment: BarChartAlignment.spaceBetween,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: interval,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: c.line, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 54,
                  interval: interval * 2,
                  getTitlesWidget: (v, meta) => SideTitleWidget(
                    meta: meta,
                    child: Text(
                      format.money(v.round(), compact: true),
                      style: _axis(context),
                    ),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 26,
                  getTitlesWidget: (v, meta) {
                    final i = v.toInt();
                    // Jeden zweiten Monat beschriften, der aktuelle immer.
                    if ((months.length - 1 - i).isOdd) {
                      return const SizedBox.shrink();
                    }
                    return SideTitleWidget(
                      meta: meta,
                      child: Text(
                        format.monthShort(months[i].start),
                        style: _axis(context),
                      ),
                    );
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => c.panelRaised,
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                  '${format.monthYearShort(months[group.x].start)}\n',
                  context.text.bodySmall!,
                  children: [
                    TextSpan(
                      text: format.money(values[group.x]),
                      style: context.text.bodyMedium!.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            barGroups: [
              for (final (i, v) in values.indexed)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: v.toDouble(),
                      width: 14,
                      color: c.series.first,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Anteile je Kostengruppe. Die Legende nennt Betrag und Anteil, damit die
/// Farbe nie allein trägt. Jede Gruppe behält immer dieselbe Farbe.
class CostBreakdown extends StatelessWidget {
  const CostBreakdown({super.key, required this.data, required this.format});
  final Map<ExpenseGroup, int> data;
  final Formatters format;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = data.values.fold(0, (a, b) => a + b);
    final groups = [
      for (final g in ExpenseGroup.values)
        if ((data[g] ?? 0) > 0) g,
    ];
    return Column(
      children: [
        ExcludeSemantics(
          child: SizedBox(
            height: 170,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  duration: _motion(context),
                  PieChartData(
                    startDegreeOffset: -90,
                    centerSpaceRadius: 56,
                    sectionsSpace: groups.length > 1 ? 2 : 0,
                    sections: [
                      for (final g in groups)
                        PieChartSectionData(
                          value: data[g]!.toDouble(),
                          color: c.series[g.index],
                          radius: 24,
                          showTitle: false,
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 96,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      format.money(total, compact: true),
                      style: AppTheme.figures.copyWith(
                        fontSize: 26,
                        color: c.text,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final g in groups)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: c.series[g.index],
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(groupLabel(context.l, g))),
                  Text(
                    '${format.decimal(data[g]! * 100 / total, digits: 0)} %',
                    style: context.text.bodySmall,
                  ),
                  const SizedBox(width: 14),
                  Text(
                    format.money(data[g]!),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Verbrauch je Messstrecke. Braucht mindestens zwei Messwerte.
class ConsumptionChart extends StatelessWidget {
  const ConsumptionChart({
    super.key,
    required this.points,
    required this.unit,
    required this.format,
  });
  final List<ConsumptionPoint> points;
  final String unit;
  final Formatters format;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final values = [for (final p in points) p.per100Km];
    final interval = _niceInterval(values.reduce(math.max));
    return Semantics(
      label: [
        for (final p in points)
          '${format.date(p.at)}: ${format.decimal(p.per100Km)} $unit',
      ].join(', '),
      excludeSemantics: true,
      child: SizedBox(
        height: 180,
        child: LineChart(
          duration: _motion(context),
          LineChartData(
            minY: 0,
            maxY: interval * 4,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: interval,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: c.line, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 34,
                  interval: interval * 2,
                  getTitlesWidget: (v, meta) => SideTitleWidget(
                    meta: meta,
                    child: Text(
                      format.decimal(v, digits: v % 1 == 0 ? 0 : 1),
                      style: _axis(context),
                    ),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 26,
                  interval: 1,
                  getTitlesWidget: (v, meta) {
                    final i = v.round();
                    if (i != 0 && i != points.length - 1) {
                      return const SizedBox.shrink();
                    }
                    return SideTitleWidget(
                      meta: meta,
                      fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                      child: Text(
                        format.date(points[i].at),
                        style: _axis(context),
                      ),
                    );
                  },
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => c.panelRaised,
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItems: (spots) => [
                  for (final s in spots)
                    LineTooltipItem(
                      '${format.date(points[s.x.round()].at)}\n',
                      context.text.bodySmall!,
                      children: [
                        TextSpan(
                          text: '${format.decimal(s.y)} $unit',
                          style: context.text.bodyMedium!.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: [
                  for (final (i, v) in values.indexed) FlSpot(i.toDouble(), v),
                ],
                color: c.series.first,
                barWidth: 2,
                dotData: FlDotData(
                  getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                    radius: 4,
                    color: c.series.first,
                    strokeWidth: 2,
                    strokeColor: c.panel,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
