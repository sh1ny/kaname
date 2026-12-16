import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// Visible progress and results own their announcements. Replacing the widget
/// or its message also discards any pending message from the background.
class NativeStatus extends StatefulWidget {
  /// Prefer platform announcements where supported and a live region otherwise.
  const NativeStatus(
    this.message, {
    required this.child,
    this.alert = false,
    this.delay = false,
    this.header = false,
    super.key,
  });

  /// Spoken text, including context that a short visual heading may omit.
  final String message;

  /// Content that remains readable even when the announcement is delayed.
  final Widget child;

  /// Failures and storage warnings take priority over progress.
  final bool alert;

  /// Avoid speaking the initial check if it finishes within a second.
  final bool delay;

  /// Preserve the heading in the accessibility tree.
  final bool header;

  @override
  State<NativeStatus> createState() => _NativeStatusState();
}

/// A browser can own focus even when the app is still visible.
bool get appHasFocus => switch (WidgetsBinding.instance.lifecycleState) {
  null || AppLifecycleState.resumed => true,
  _ => false,
};

class _NativeStatusState extends State<NativeStatus>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _pending = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _queue();
  }

  @override
  void didUpdateWidget(NativeStatus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message != widget.message ||
        oldWidget.delay != widget.delay) {
      _queue();
    }
  }

  void _queue() {
    _timer?.cancel();
    _timer = null;
    _pending = true;
    if (widget.delay) {
      _timer = Timer(const Duration(seconds: 1), () {
        setState(() {
          _timer = null;
        });
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_pending) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final explicit = MediaQuery.supportsAnnounceOf(context);
    final ready = appHasFocus && _timer == null;
    if (_pending && ready) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_pending || !appHasFocus || _timer != null) return;
        _pending = false;
        if (explicit) {
          unawaited(
            SemanticsService.sendAnnouncement(
              View.of(context),
              widget.message,
              Directionality.of(context),
              assertiveness: widget.alert
                  ? Assertiveness.assertive
                  : Assertiveness.polite,
            ),
          );
        }
      });
    }
    return Semantics(
      container: true,
      header: widget.header,
      liveRegion: !explicit && ready,
      label: widget.message,
      excludeSemantics: true,
      child: widget.child,
    );
  }
}
