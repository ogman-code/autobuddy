import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// Farben über das Material-Schema hinaus.
///
/// Statusfarben stehen nie allein, sondern immer mit Symbol oder Text. Die
/// Diagrammfarben sind auf Unterscheidbarkeit bei Farbfehlsichtigkeit geprüft;
/// ihre Reihenfolge darf nicht geändert werden.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.panel,
    required this.panelRaised,
    required this.line,
    required this.text,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.good,
    required this.warning,
    required this.critical,
    required this.series,
    required this.glass,
    required this.glassEdge,
    required this.glow,
    required this.shadow,
  });

  final Color background;
  final Color panel;
  final Color panelRaised;
  final Color line;
  final Color text;
  final Color textMuted;
  final Color accent;
  final Color onAccent;
  final Color good;
  final Color warning;
  final Color critical;
  final List<Color> series;

  /// Durchscheinende Kartenfläche und ihre helle Kante.
  final Color glass;
  final Color glassEdge;

  /// Lichtschein hinter dem Seiteninhalt.
  final Color glow;
  final Color shadow;

  static const dark = AppColors(
    background: Color(0xFF090B0F),
    panel: Color(0xFF15191F),
    panelRaised: Color(0xFF212832),
    line: Color(0xFF2B333E),
    text: Color(0xFFEEF1F5),
    textMuted: Color(0xFF9AA5B4),
    accent: Color(0xFF4C8DFF),
    onAccent: Color(0xFF06101F),
    good: Color(0xFF35C77B),
    warning: Color(0xFFFFA63D),
    critical: Color(0xFFFF6A5F),
    series: [
      Color(0xFF338CED),
      Color(0xFFE76624),
      Color(0xFF00A888),
      Color(0xFFD28E05),
      Color(0xFFE24D8B),
      Color(0xFF0AAC23),
    ],
    glass: Color(0x1C8FB0E0),
    glassEdge: Color(0x1FB4CCF0),
    glow: Color(0x4D2B62C4),
    shadow: Color(0x80000000),
  );

  static const light = AppColors(
    background: Color(0xFFF2F4F8),
    panel: Color(0xFFFFFFFF),
    panelRaised: Color(0xFFE9EDF2),
    line: Color(0xFFD8DEE6),
    text: Color(0xFF12161C),
    textMuted: Color(0xFF566070),
    accent: Color(0xFF1259D6),
    onAccent: Color(0xFFFFFFFF),
    good: Color(0xFF0B7A41),
    warning: Color(0xFFA85600),
    critical: Color(0xFFC2261C),
    series: [
      Color(0xFF257DE0),
      Color(0xFFF47230),
      Color(0xFF00B894),
      Color(0xFFF2A600),
      Color(0xFFEE7FAC),
      Color(0xFF008A17),
    ],
    glass: Color(0xD9FFFFFF),
    glassEdge: Color(0x0F1B2A44),
    glow: Color(0x666FA3FF),
    shadow: Color(0x291B2A44),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      background: mix(background, other.background),
      panel: mix(panel, other.panel),
      panelRaised: mix(panelRaised, other.panelRaised),
      line: mix(line, other.line),
      text: mix(text, other.text),
      textMuted: mix(textMuted, other.textMuted),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      good: mix(good, other.good),
      warning: mix(warning, other.warning),
      critical: mix(critical, other.critical),
      series: [
        for (var i = 0; i < series.length; i++) mix(series[i], other.series[i]),
      ],
      glass: mix(glass, other.glass),
      glassEdge: mix(glassEdge, other.glassEdge),
      glow: mix(glow, other.glow),
      shadow: mix(shadow, other.shadow),
    );
  }
}

abstract final class AppTheme {
  static const radius = 26.0;

  /// Schrift für Messwerte, mit gleich breiten Ziffern.
  static const figures = TextStyle(
    fontFamily: 'Barlow',
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
    height: 1.05,
  );

  static final dark = _build(Brightness.dark, AppColors.dark);
  static final light = _build(Brightness.light, AppColors.light);

  static ThemeData _build(Brightness brightness, AppColors c) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: c.accent,
          brightness: brightness,
        ).copyWith(
          primary: c.accent,
          onPrimary: c.onAccent,
          secondaryContainer: Color.alphaBlend(
            c.accent.withValues(alpha: .2),
            c.panel,
          ),
          onSecondaryContainer: c.text,
          surface: c.background,
          onSurface: c.text,
          onSurfaceVariant: c.textMuted,
          surfaceContainerLowest: c.background,
          surfaceContainerLow: c.panel,
          surfaceContainer: c.panel,
          surfaceContainerHigh: c.panel,
          surfaceContainerHighest: c.panelRaised,
          outline: c.textMuted,
          outlineVariant: c.line,
          error: c.critical,
          onError: c.onAccent,
        );
    final base = ThemeData(
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: 'Barlow',
    );
    final text = base.textTheme
        .apply(bodyColor: c.text, displayColor: c.text)
        .copyWith(
          headlineMedium: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 30,
            height: 1.1,
            letterSpacing: -.5,
            fontWeight: FontWeight.w700,
            color: c.text,
          ),
          titleLarge: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 21,
            height: 1.2,
            fontWeight: FontWeight.w700,
            color: c.text,
          ),
          titleMedium: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 17,
            height: 1.25,
            fontWeight: FontWeight.w600,
            color: c.text,
          ),
          bodyLarge: TextStyle(
            letterSpacing: 0,
            fontSize: 16,
            height: 1.4,
            color: c.text,
          ),
          bodyMedium: TextStyle(
            letterSpacing: 0,
            fontSize: 15,
            height: 1.4,
            color: c.text,
          ),
          bodySmall: TextStyle(
            letterSpacing: 0,
            fontSize: 13.5,
            height: 1.35,
            color: c.textMuted,
          ),
          labelLarge: TextStyle(
            letterSpacing: 0,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: c.text,
          ),
        )
        .apply(fontFamily: 'Barlow');
    const pill = StadiumBorder();
    return base.copyWith(
      extensions: [c],
      textTheme: text,
      scaffoldBackgroundColor: c.background,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        indicatorColor: c.accent.withValues(alpha: .18),
        height: 66,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontFamily: 'Barlow',
            fontSize: 11.5,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? c.text : c.textMuted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? c.accent : c.textMuted,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 54),
          shape: pill,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 54),
          shape: pill,
          backgroundColor: c.glass,
          side: BorderSide(color: c.glassEdge),
          foregroundColor: c.text,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          textStyle: text.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.glass,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: TextStyle(color: c.textMuted),
        helperMaxLines: 3,
        errorMaxLines: 3,
        border: _border(c.glassEdge),
        enabledBorder: _border(c.glassEdge),
        focusedBorder: _border(c.accent, 2),
        errorBorder: _border(c.critical),
        focusedErrorBorder: _border(c.critical, 2),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: c.glass,
        selectedColor: scheme.secondaryContainer,
        side: BorderSide(color: c.glassEdge),
        shape: pill,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        labelStyle: TextStyle(
          fontFamily: 'Barlow',
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
          color: c.text,
        ),
        showCheckmark: false,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.panel,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.panel,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.panel,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.text,
        contentTextStyle: TextStyle(
          fontFamily: 'Barlow',
          fontSize: 15,
          color: c.background,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      dividerTheme: DividerThemeData(color: c.line, space: 1, thickness: 1),
    );
  }

  static OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: color, width: width),
      );
}

extension AppContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
  AppLocalizations get l => AppLocalizations.of(this);
}
