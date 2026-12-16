import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The same warning treatment on the signed-out gate and the approval sheet.
enum NativeTone { information, warning, error }

/// A single announcement, split visually at a translated boundary.
final class NativeMessage extends StatelessWidget {
  const NativeMessage(this.heading, this.detail, {super.key});
  const NativeMessage.single(this.heading, {super.key}) : detail = null;
  final String heading;
  final String? detail;
  String get spoken => detail == null ? heading : '$heading $detail';

  @override
  Widget build(BuildContext context) {
    final c = EmberColors.of(context);
    final text = DefaultTextStyle.of(context).style;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          heading,
          style: text.copyWith(
            color: text.color == c.inkSecondary ? c.ink : text.color,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (detail case final String text) Text(text),
      ],
    );
  }
}

/// A visible explanation with a non-color cue. The caller owns announcements.
final class NativePanel extends StatelessWidget {
  /// Keep buttons outside any semantics label replacing the panel's text.
  const NativePanel(this.tone, {required this.child, super.key});

  /// Whether this is information, a recoverable warning or a failure.
  final NativeTone tone;

  /// A message and any associated recovery controls.
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final c = EmberColors.of(context);
    final (bg, line, ink) = switch (tone) {
      NativeTone.information => (c.raised, c.hairlineStrong, c.inkSecondary),
      NativeTone.warning => (c.warnBg, c.warnLine, c.warnInk),
      NativeTone.error => (c.errBg, c.errLine, c.errInk),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: line),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              tone == NativeTone.information
                  ? Icons.info_outline
                  : Icons.warning_amber_rounded,
              size: 16,
              color: ink,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DefaultTextStyle(
                style: EmberType.body.copyWith(color: ink),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
