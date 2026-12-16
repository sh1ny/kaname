import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The note above Admin details, or an announced read failure.
final class AdminNotice extends StatelessWidget {
  /// [alert] marks a new error, not a description of a server setting.
  const AdminNotice({
    required this.title,
    this.detail,
    this.alert = false,
    super.key,
  }) : _warning = false;

  /// A risk read in place, not a failed operation or a live alert.
  const AdminNotice.warning({
    required this.title,
    required this.detail,
    super.key,
  }) : _warning = true,
       alert = false;

  final bool _warning;

  /// Short notice heading.
  final String title;

  /// Optional explanation beneath the heading.
  final String? detail;

  /// Indicates a failure that needs to be announced.
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    final (ink, background, line) = switch ((alert, _warning)) {
      (true, _) => (colors.errInk, colors.errBg, colors.errLine),
      (_, true) => (colors.warnInk, colors.warnBg, colors.warnLine),
      _ => (colors.inkSecondary, colors.panel, colors.hairline),
    };
    return Semantics(
      liveRegion: alert,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          border: Border.all(color: line),
          borderRadius: BorderRadius.circular(EmberRadius.m),
        ),
        child: Padding(
          padding: const EdgeInsets.all(EmberSpace.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: EmberSpace.sm,
            children: [
              Icon(
                alert || _warning
                    ? Icons.warning_amber_outlined
                    : Icons.info_outline,
                color: ink,
                size: 18,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: EmberSpace.xs,
                  children: [
                    Text(
                      title,
                      style: EmberType.uiHeading.copyWith(
                        color: alert || _warning ? ink : colors.ink,
                      ),
                    ),
                    if (detail case final text?)
                      Text(text, style: EmberType.body.copyWith(color: ink)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
