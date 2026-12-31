import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoLocalizations, DefaultCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';

/// Host-app-independent theme for Mole UI.
///
/// Always builds a fresh Material 3 [ThemeData] so host apps that set custom
/// fonts (Google Fonts, etc.) do not restyle the inspector.
abstract final class MoleTheme {
  /// Deep teal for light mode.
  static const Color seed = Color(0xFF0F6B7A);

  /// Brighter teal for dark mode.
  static const Color teal = Color(0xFF5EC8D8);

  /// The host's brightness: its material_ui theme when it has one, otherwise
  /// the platform setting (a legacy `flutter/material.dart` app).
  static Brightness brightnessOf(BuildContext context) =>
      context.findAncestorWidgetOfExactType<Theme>() != null
      ? Theme.of(context).brightness
      : MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.light;

  static ThemeData of(BuildContext context) {
    final brightness = brightnessOf(context);
    final scheme = ColorScheme.fromSeed(
      seedColor: brightness == Brightness.dark ? teal : seed,
      brightness: brightness,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          color: scheme.primary,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: scheme.primary,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.5),
        space: 1,
        thickness: 1,
      ),
    );
  }

  static const List<LocalizationsDelegate<dynamic>> _localizations = [
    _MaterialStrings(),
    _CupertinoStrings(),
  ];

  /// Wraps Mole UI in an isolated theme and its own localizations, so it
  /// works in any host app.
  ///
  /// Pass a [builder] so `Theme.of(context)` inside resolves to Mole, not
  /// the host app's fonts.
  static Widget wrap(BuildContext context, WidgetBuilder builder) {
    final child = Theme(
      data: of(context),
      child: Builder(builder: builder),
    );
    if (Localizations.maybeLocaleOf(context) == null) {
      return Localizations(
        locale: const Locale('en', 'US'),
        delegates: const [
          ..._localizations,
          DefaultWidgetsLocalizations.delegate,
        ],
        child: child,
      );
    }
    return Localizations.override(
      context: context,
      delegates: _localizations,
      child: child,
    );
  }
}

/// English material_ui strings for any host locale (the inspector is English).
class _MaterialStrings extends LocalizationsDelegate<MaterialLocalizations> {
  const _MaterialStrings();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      DefaultMaterialLocalizations.load(locale);

  @override
  bool shouldReload(_MaterialStrings old) => false;
}

class _CupertinoStrings extends LocalizationsDelegate<CupertinoLocalizations> {
  const _CupertinoStrings();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      DefaultCupertinoLocalizations.load(locale);

  @override
  bool shouldReload(_CupertinoStrings old) => false;
}
