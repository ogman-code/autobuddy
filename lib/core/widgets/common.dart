import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'glass.dart';

export 'glass.dart';

/// Durchscheinende Karte mit feiner Kante. Mit [onTap] wird sie zur Schaltfläche.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
    color: color ?? context.colors.glass,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTheme.radius),
      side: BorderSide(color: context.colors.glassEdge),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// Mehrere Zeilen in einer Karte, durch Linien getrennt.
class PanelGroup extends StatelessWidget {
  const PanelGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const Divider(indent: 16, endIndent: 16),
          child,
        ],
      ],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 28, 4, 12),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: context.text.titleLarge),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Status aus Symbol, Text und Farbe. Nie Farbe allein.
class StatusTag extends StatelessWidget {
  const StatusTag({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
  });
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 17, color: color),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          label,
          style: context.text.bodySmall!.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });
  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32) + MediaQuery.paddingOf(context),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconBadge(icon, size: 92),
            const SizedBox(height: 20),
            Text(
              title,
              style: context.text.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: context.text.bodyMedium!.copyWith(
                color: context.colors.textMuted,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 24), action!],
          ],
        ),
      ),
    ),
  );
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(context.l.errorGeneric, textAlign: TextAlign.center),
        TextButton(onPressed: onRetry, child: Text(context.l.retry)),
      ],
    ),
  );
}

/// Platzhalter beim Laden. Verzichtet bei reduzierter Bewegung aufs Pulsieren.
class SkeletonList extends StatefulWidget {
  const SkeletonList({super.key, this.heights = const [220, 56, 96, 96, 140]});
  final List<double> heights;

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: .45,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context)
        ? _pulse.value = 1
        : _pulse.repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _pulse,
    child: ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16) + MediaQuery.paddingOf(context),
      children: [
        for (final h in widget.heights)
          Container(
            height: h,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: context.colors.glass,
              borderRadius: BorderRadius.circular(AppTheme.radius),
            ),
          ),
      ],
    ),
  );
}

/// Begrenzt die Zeilenlänge auf Tablets und im Querformat.
class PageBody extends StatelessWidget {
  const PageBody({
    super.key,
    required this.children,
    this.bottom = 32,
    this.header,
  });
  final List<Widget> children;

  /// Randloser Kopf, der mit der Seite scrollt.
  final Widget? header;
  final double bottom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = box.maxWidth > 672 ? (box.maxWidth - 640) / 2 : 16.0;
      return ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.only(
          top: header == null ? 8 + MediaQuery.paddingOf(context).top : 0,
          bottom: bottom + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          ?header,
          for (final child in children)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: side),
              child: child,
            ),
        ],
      );
    },
  );
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  bool destructive = true,
}) async {
  final result = await showAdaptiveDialog<bool>(
    context: context,
    builder: (context) => AlertDialog.adaptive(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.l.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: destructive
              ? TextButton.styleFrom(foregroundColor: context.colors.critical)
              : null,
          child: Text(action),
        ),
      ],
    ),
  );
  return result ?? false;
}

Future<bool> confirmDelete(BuildContext context, {String? body}) => confirm(
  context,
  title: context.l.deleteConfirmTitle,
  body: body ?? context.l.deleteConfirmBody,
  action: context.l.delete,
);

/// Führt eine Aktion aus und meldet Fehler, statt sie zu verschlucken.
/// Liefert `true` bei Erfolg.
Future<bool> guarded(BuildContext context, Future<void> Function() run) async {
  try {
    await run();
    unawaited(HapticFeedback.lightImpact());
    return true;
  } catch (_) {
    if (context.mounted) showMessage(context, context.l.errorGeneric);
    return false;
  }
}
