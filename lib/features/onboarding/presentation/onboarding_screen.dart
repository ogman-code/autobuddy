import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../auth/data/auth_repository.dart';
import '../../dashboard/presentation/cluster_gauge.dart';
import '../../settings/data/settings_controller.dart';
import '../../settings/presentation/settings_screens.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingState();
}

class _OnboardingState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;
  bool _accepted = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish({required bool signIn}) async {
    final router = GoRouter.of(context);
    final ok = await guarded(
      context,
      () => ref.read(settingsProvider.notifier).completeOnboarding(),
    );
    if (!ok) return;
    router.go('/home');
    if (signIn) unawaited(router.push('/auth'));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.colors;
    final hasCloud = ref.watch(authRepositoryProvider) != null;
    final fmt = ref.watch(formattersProvider);

    final pages = [
      (
        l.onbTitle1,
        l.onbBody1,
        ClusterGauge(
          value: fmt.odometerValue(84200000),
          unit: fmt.distanceUnit,
          caption: Text(l.odometer, style: context.text.bodySmall),
          progress: .62,
          progressColor: c.accent,
          semanticLabel: l.odometer,
        ),
      ),
      (l.onbTitle2, l.onbBody2, const _CountingExample()),
      (
        l.onbTitle3,
        l.onbBody3,
        Icon(Icons.lock_rounded, size: 112, color: c.accent),
      ),
    ];
    final last = _page == pages.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => showLanguagePicker(context, ref),
                icon: const Icon(Icons.language_rounded, size: 20),
                label: Text(supportedLanguages[ref.watch(languageProvider)]!),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  for (final (title, body, art) in pages)
                    Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(child: art),
                              const SizedBox(height: 36),
                              Text(title, style: context.text.headlineMedium),
                              const SizedBox(height: 10),
                              Text(
                                body,
                                style: context.text.bodyLarge!.copyWith(
                                  color: c.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < pages.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.all(4),
                      width: i == _page ? 22 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: i == _page ? c.accent : c.line,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: !last
                    ? SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () => _pages.nextPage(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                          ),
                          child: Text(l.next),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          CheckboxListTile(
                            value: _accepted,
                            onChanged: (v) => setState(() => _accepted = v!),
                            controlAffinity: ListTileControlAffinity.leading,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              l.onbAcceptTerms,
                              style: context.text.bodyMedium,
                            ),
                          ),
                          Wrap(
                            alignment: WrapAlignment.center,
                            children: [
                              TextButton(
                                onPressed: () => context.push('/legal/terms'),
                                child: Text(l.termsOfUse),
                              ),
                              TextButton(
                                onPressed: () => context.push('/legal/privacy'),
                                child: Text(l.privacyPolicy),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          FilledButton(
                            onPressed: _accepted
                                ? () => _finish(signIn: false)
                                : null,
                            child: Text(l.onbStartGuest),
                          ),
                          if (hasCloud) ...[
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: _accepted
                                  ? () => _finish(signIn: true)
                                  : null,
                              child: Text(l.onbSignIn),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Zeigt das Zählprinzip an einem Beispiel: eigenes Auto zählt, Bus nicht.
class _CountingExample extends ConsumerWidget {
  const _CountingExample();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final c = context.colors;
    final fmt = ref.watch(formattersProvider);
    Widget row(IconData icon, String label, String value, {bool off = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Icon(icon, color: off ? c.textMuted : c.accent),
              const SizedBox(width: 14),
              Expanded(child: Text(label)),
              Text(
                value,
                style: AppTheme.figures.copyWith(
                  fontSize: 22,
                  color: off ? c.textMuted : c.text,
                  decoration: off ? TextDecoration.lineThrough : null,
                ),
              ),
            ],
          ),
        );
    return Panel(
      child: Column(
        children: [
          row(Icons.speed_rounded, l.odometer, fmt.odometer(10000000)),
          row(
            Icons.directions_car_rounded,
            l.answerMine,
            '+ ${fmt.odometer(50000)}',
          ),
          row(
            Icons.directions_bus_rounded,
            l.answerTransit,
            '+ ${fmt.odometer(20000)}',
            off: true,
          ),
          const Divider(height: 20),
          row(Icons.speed_rounded, l.odometerEstimated, fmt.odometer(10050000)),
        ],
      ),
    );
  }
}
