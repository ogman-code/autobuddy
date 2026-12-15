import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

/// Rundinstrument: Kilometerstand in der Mitte, der Bogen zeigt das
/// verbrauchte Wartungsintervall. Ohne bekanntes Intervall bleibt er leer.
class ClusterGauge extends StatelessWidget {
  const ClusterGauge({
    super.key,
    required this.value,
    required this.unit,
    required this.caption,
    required this.progress,
    required this.progressColor,
    required this.semanticLabel,
    this.onTap,
  });

  final String value;
  final String unit;
  final Widget caption;
  final double? progress;
  final Color progressColor;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: semanticLabel,
      button: onTap != null,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: AspectRatio(
            aspectRatio: 1.36,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress ?? 0),
              duration: still
                  ? Duration.zero
                  : const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, p, child) => CustomPaint(
                painter: _DialPainter(
                  progress: progress == null ? null : p,
                  track: c.line,
                  color: progressColor,
                  needle: c.text,
                ),
                child: child,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(56, 64, 56, 0),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              value,
                              style: AppTheme.figures.copyWith(
                                fontSize: 54,
                                color: c.text,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              unit,
                              style: AppTheme.figures.copyWith(
                                fontSize: 22,
                                color: c.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 230),
                        child: caption,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.progress,
    required this.track,
    required this.color,
    required this.needle,
  });

  final double? progress;
  final Color track;
  final Color color;
  final Color needle;

  static const _start = math.pi * 0.86;
  static const _sweep = math.pi * 1.28;
  static const _ticks = 56;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width / 2, size.height * .72) - 6;
    final center = Offset(size.width / 2, radius + 6);
    final filled = (progress ?? 0) * _ticks;
    for (var i = 0; i <= _ticks; i++) {
      final angle = _start + _sweep * i / _ticks;
      final dir = Offset(math.cos(angle), math.sin(angle));
      final major = i % 14 == 0;
      final active = progress != null && i <= filled;
      canvas.drawLine(
        center + dir * (radius - (major ? 22 : 14)),
        center + dir * radius,
        Paint()
          ..color = active ? color : track
          ..strokeWidth = major ? 4 : 3
          ..strokeCap = StrokeCap.round,
      );
    }
    if (progress != null) {
      final angle = _start + _sweep * progress!;
      final dir = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + dir * (radius - 34),
        center + dir * (radius + 2),
        Paint()
          ..color = needle
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}
