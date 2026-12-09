import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'esi_sso/logic/session_gate.dart';
import 'esi_sso/ui/gate_page.dart';
import 'l10n/generated/app_localizations.dart';
import 'server/ui/server_indicator.dart';
import 'settings/logic/theme_choice_notifier.dart';
import 'shell/logic/area_registry.dart';
import 'shell/logic/area_visibility.dart';
import 'shell/logic/router.dart';
import 'static_data/logic/server_static_data_status_notifier.dart';

/// The Kaname app: the shell over the registered modules' areas
/// ([areaRegistryProvider]).
///
/// Carried constraint C5: `themeAnimationDuration: Duration.zero` stays on the
/// app's `MaterialApp`. Ember switches themes instantly, so a theme change
/// shows on the next frame with no animated blend of surfaces.
///
/// The router is created once, when the state is created, never per build. The
/// theme mode follows [themeChoiceProvider]; the server and theme providers
/// are overridden by `main()` and by tests.
class KanameApp extends ConsumerStatefulWidget {
  /// Creates the app, starting at [initialLocation].
  const KanameApp({this.initialLocation = shellRootPath, super.key});

  /// The location the router starts at.
  final String initialLocation;

  @override
  ConsumerState<KanameApp> createState() => _KanameAppState();
}

class _KanameAppState extends ConsumerState<KanameApp> {
  final _gateChanges = _GateChanges();

  @override
  void initState() {
    super.initState();
    // The router's redirect reads the gate, and runs again when it changes.
    ref.listenManual(gateProvider, (_, _) => _gateChanges.notify());
  }

  late final GoRouter _router = buildRouter(
    registry: ref.read(areaRegistryProvider),
    // The first visible area's landing page; while none is visible, the
    // not-found state.
    rootLocation: () =>
        ref.read(visibleAreasProvider).firstOrNull?.landing.path ??
        notFoundPath,
    initialLocation: widget.initialLocation,
    statusBarTrailing: const ServerStatusIndicator(),
    gateOpen: () => ref.read(gateProvider) is GateOpen,
    refreshListenable: _gateChanges,
    gated: (context, location, frame) =>
        GateHost(location: location, frame: frame),
  );

  @override
  void dispose() {
    _router.dispose();
    _gateChanges.dispose();
    super.dispose();
  }

  /// Uses standalone Material delegates until Flutter's generator emits them.
  /// See https://github.com/flutter/flutter/issues/191072.
  @override
  Widget build(BuildContext context) {
    final choice = ref.watch(themeChoiceProvider);
    return StaticDataSettingsVisibilityBinding(
      router: _router,
      child: MaterialApp.router(
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        routerConfig: _router,
        theme: EmberTheme.light(),
        darkTheme: EmberTheme.dark(),
        themeMode: choice.themeMode,
        themeAnimationDuration: Duration.zero,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
  }
}

/// Tells the router that the gate changed.
final class _GateChanges extends ChangeNotifier {
  void notify() => notifyListeners();
}
