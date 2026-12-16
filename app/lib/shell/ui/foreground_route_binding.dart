import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../access_control/logic/access_visibility.dart';

/// Publishes the visible route independently of the pages and their readers.
class ForegroundRouteBinding extends ConsumerStatefulWidget {
  /// Attaches to [router]; [active] is false while sign-in covers the frame.
  const ForegroundRouteBinding({
    required this.router,
    required this.child,
    this.active = true,
    super.key,
  });

  /// The app's route delegate.
  final GoRouter router;

  /// Whether the sign-in gate allows the app to show the frame.
  final bool active;

  /// The application below this binding.
  final Widget child;

  @override
  ConsumerState<ForegroundRouteBinding> createState() =>
      _ForegroundRouteBindingState();
}

class _ForegroundRouteBindingState extends ConsumerState<ForegroundRouteBinding>
    with WidgetsBindingObserver {
  late bool _foreground;

  @override
  void initState() {
    super.initState();
    _foreground = _isVisible(WidgetsBinding.instance.lifecycleState);
    WidgetsBinding.instance.addObserver(this);
    widget.router.routerDelegate.addListener(_routeChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _update();
    });
  }

  @override
  void didUpdateWidget(ForegroundRouteBinding oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.router != widget.router) {
      oldWidget.router.routerDelegate.removeListener(_routeChanged);
      widget.router.routerDelegate.addListener(_routeChanged);
    }
    if (oldWidget.router != widget.router ||
        oldWidget.active != widget.active) {
      _routeChanged();
    }
  }

  bool _isVisible(AppLifecycleState? state) => switch (state) {
    null || AppLifecycleState.resumed || AppLifecycleState.inactive => true,
    AppLifecycleState.hidden ||
    AppLifecycleState.paused ||
    AppLifecycleState.detached => false,
  };

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = _isVisible(state);
    _update();
  }

  void _routeChanged() {
    // The delegate changes on system Back as well as GoRouter.push/pop.
    // Defer provider writes until the router has finished this build.
    scheduleMicrotask(() {
      if (mounted) _update();
    });
  }

  void _update() {
    final delegate = widget.router.routerDelegate;
    final path =
        !_foreground || !widget.active || delegate.currentConfiguration.isEmpty
        ? null
        : accessDestination(delegate.state.uri);
    ref.read(connectedAccessVisibilityProvider.notifier).show(path);
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_routeChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
