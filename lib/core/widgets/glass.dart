import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Milchglas: zeichnet den Inhalt dahinter weich. Nur für schwebende Flächen
/// wie Navigation und Kopfzeile, denn jede Instanz kostet Renderzeit. Karten
/// verwenden stattdessen die durchscheinende Farbe [AppColors.glass].
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, required this.radius});
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: [
          BoxShadow(
            color: c.shadow,
            blurRadius: 28,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.panel.withValues(alpha: .72),
              borderRadius: shape,
              border: Border.all(color: c.glassEdge),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Seite mit weichem Lichtverlauf, vor dem die Glasflächen Tiefe bekommen.
/// Der Inhalt läuft unter der Kopfzeile durch; [PageBody] hält den Abstand.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.bottomNavigationBar,
    this.glow = true,
  });
  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? bottomNavigationBar;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(color: c.background),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(.9, -1.1),
            radius: 1.5,
            colors: [
              glow ? c.glow : c.glow.withValues(alpha: 0),
              c.glow.withValues(alpha: 0),
            ],
          ),
        ),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBodyBehindAppBar: true,
          appBar: appBar,
          body: body,
          bottomNavigationBar: bottomNavigationBar,
        ),
      ),
    );
  }
}

/// Kopfzeile aus Milchglas. [large] für die Hauptbereiche.
class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GlassAppBar({super.key, this.title, this.actions, this.large = false});
  final Widget? title;
  final List<Widget>? actions;
  final bool large;

  double get _height => large ? 64 : 56;

  @override
  Size get preferredSize => Size.fromHeight(_height);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppBar(
      toolbarHeight: _height,
      backgroundColor: Colors.transparent,
      centerTitle: !large,
      titleSpacing: large ? 20 : null,
      titleTextStyle: large
          ? context.text.headlineMedium!.copyWith(fontSize: 32)
          : context.text.titleMedium,
      title: title,
      actions: actions == null
          ? null
          : [...actions!, const SizedBox(width: 12)],
      flexibleSpace: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          // Läuft nach unten aus, damit in Ruhelage keine Kante sichtbar ist.
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  c.background.withValues(alpha: .7),
                  c.background.withValues(alpha: 0),
                ],
              ),
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

/// Runde Schaltfläche in der Kopfzeile.
class BarButton extends StatelessWidget {
  const BarButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.primary = false,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IconButton(
      icon: Icon(icon, size: 22),
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: primary ? c.accent : c.glass,
        foregroundColor: primary ? c.onAccent : c.text,
        side: primary ? null : BorderSide(color: c.glassEdge),
      ),
    );
  }
}

/// Symbol auf getönter Fläche, einheitlich für alle Listen.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.color, this.size = 38});
  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.colors.accent;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(size * .32),
      ),
      child: Icon(icon, size: size * .54, color: tint),
    );
  }
}

/// Fortschrittsring mit Symbol. Ohne [progress] eine getönte Scheibe, damit
/// es nicht nach null Prozent aussieht.
class RingIcon extends StatelessWidget {
  const RingIcon({
    super.key,
    required this.icon,
    required this.color,
    required this.progress,
    this.size = 50,
  });
  final IconData icon;
  final Color color;
  final double? progress;
  final double size;

  @override
  Widget build(BuildContext context) => progress == null
      ? DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: .18),
          ),
          child: _icon,
        )
      : _ring(context, progress!);

  Widget get _icon => SizedBox.square(
    dimension: size,
    child: Icon(icon, size: size * .44, color: color),
  );

  Widget _ring(BuildContext context, double value) =>
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1)),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, p, child) => CustomPaint(
          painter: RingPainter(
            progress: p,
            color: color,
            track: color.withValues(alpha: .18),
            width: size * .1,
          ),
          child: child,
        ),
        child: _icon,
      );
}

class RingPainter extends CustomPainter {
  const RingPainter({
    required this.progress,
    required this.color,
    required this.track,
    required this.width,
  });
  final double progress;
  final Color color;
  final Color track;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(rect, stroke..color = track);
    if (progress > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        stroke..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.track != track ||
      old.width != width;
}
