import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A read action that keeps keyboard focus in place while it is disabled.
final class AdminReadButton extends StatefulWidget {
  /// [onPressed] is absent while a read is running.
  const AdminReadButton({
    required this.label,
    required this.onPressed,
    this.primary = false,
    super.key,
  });

  /// Visible and spoken action label.
  final String label;

  /// The action available now, if any.
  final VoidCallback? onPressed;

  /// Gives the recovery action prominence when there was no answer.
  final bool primary;

  @override
  State<AdminReadButton> createState() => _AdminReadButtonState();
}

final class _AdminReadButtonState extends State<AdminReadButton> {
  final _button = FocusNode(debugLabel: 'Admin read action');
  final _hold = FocusNode(debugLabel: 'Pending Admin read');

  @override
  void didUpdateWidget(AdminReadButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onPressed == null && _button.hasPrimaryFocus) {
      _hold.requestFocus();
    } else if (widget.onPressed != null && _hold.hasPrimaryFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.onPressed != null && _hold.hasPrimaryFocus) {
          _button.requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    _button.dispose();
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _hold,
    skipTraversal: true,
    child: ListenableBuilder(
      listenable: _hold,
      builder: (context, child) => DecoratedBox(
        decoration: ShapeDecoration(
          shape: EmberFocusBorder(
            radius: EmberRadius.m,
            focus: EmberColors.of(context).focus,
            ring: _hold.hasPrimaryFocus ? 1 : 0,
          ),
        ),
        child: child,
      ),
      child: widget.primary
          ? FilledButton(
              focusNode: _button,
              onPressed: widget.onPressed,
              child: Text(widget.label),
            )
          : OutlinedButton(
              focusNode: _button,
              onPressed: widget.onPressed,
              child: Text(widget.label),
            ),
    ),
  );
}
