import 'package:material_ui/material_ui.dart';

import 'mole_theme.dart';

/// The self-contained world the inspector screens live in: its own theme,
/// localizations, snack bars and navigator.
///
/// Because nothing inside depends on the host app's `MaterialApp`, the same
/// screens work under material_ui and legacy `flutter/material.dart`.
class MoleShell extends StatefulWidget {
  const MoleShell({super.key, required this.builder});

  final WidgetBuilder builder;

  /// A back button that leaves the inspector, for its first screen; `null`
  /// elsewhere so the app bar picks its own.
  static Widget? leading(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<_ShellScope>();
    if (scope == null || scope.outer == null) return null;
    if (ModalRoute.of(context)?.isFirst != true) return null;
    final outer = scope.outer!;
    if (!outer.canPop()) return null;
    return BackButton(onPressed: outer.maybePop);
  }

  @override
  State<MoleShell> createState() => _MoleShellState();
}

class _MoleShellState extends State<MoleShell> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    // Already inside an inspector: reuse it.
    if (context.getInheritedWidgetOfExactType<_ShellScope>() != null) {
      return Builder(builder: widget.builder);
    }
    final outer = Navigator.maybeOf(context);
    return MoleTheme.wrap(
      context,
      (context) => _ShellScope(
        builder: widget.builder,
        outer: outer,
        child: ScaffoldMessenger(
          child: NavigatorPopHandler<Object?>(
            onPopWithResult: (_) => _navigator.currentState?.maybePop(),
            child: Navigator(
              key: _navigator,
              onGenerateRoute: (settings) => PageRouteBuilder<void>(
                settings: settings,
                pageBuilder: (_, _, _) => const _ShellHome(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShellScope extends InheritedWidget {
  const _ShellScope({
    required this.builder,
    required this.outer,
    required super.child,
  });

  final WidgetBuilder builder;
  final NavigatorState? outer;

  @override
  bool updateShouldNotify(_ShellScope oldWidget) => true;
}

/// Rebuilds with the shell, which a route's `pageBuilder` alone would not.
class _ShellHome extends StatelessWidget {
  const _ShellHome();

  @override
  Widget build(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_ShellScope>()!
      .builder(context);
}
