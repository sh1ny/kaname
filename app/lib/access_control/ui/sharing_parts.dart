import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../settings/ui/settings_screen.dart';
import '../logic/sharing_rules.dart';
import 'sharing_words.dart';

/// Muted text beside a name or under a control.
TextStyle sharingMuted(BuildContext context) => EmberType.body.copyWith(
  fontSize: 12.5,
  letterSpacing: 0,
  color: EmberColors.of(context).inkTertiary,
);

/// The name of a kind, a version or a box.
///
/// It starts from a token of its weight: the body token fixes the font's
/// weight axis, so a copy of it with another weight looks the same.
TextStyle sharingStrong(BuildContext context) => EmberType.control.copyWith(
  fontSize: EmberType.body.fontSize,
  color: EmberColors.of(context).ink,
);

/// Secondary text such as the lines of a change.
TextStyle sharingQuiet(BuildContext context) =>
    EmberType.body.copyWith(color: EmberColors.of(context).inkSecondary);

/// The colours of a [SharingBanner].
enum SharingTone {
  /// A fact, not a warning.
  neutral,

  /// Something that needs a look.
  warning,

  /// Something that failed.
  error,
}

/// The kit's inline banner: what happened, what it means, and one action.
final class SharingBanner extends StatelessWidget {
  /// Creates the banner. [live] says that a screen reader speaks it on arrival.
  const SharingBanner({
    required this.title,
    this.detail,
    this.tone = SharingTone.neutral,
    this.live = false,
    this.action,
    this.run,
    this.actionFocus,
    super.key,
  });

  /// The first line.
  final String title;

  /// The rest of the message.
  final String? detail;

  /// Its colours.
  final SharingTone tone;

  /// Whether it is announced.
  final bool live;

  /// The button's text, or null for no button.
  final String? action;

  /// What the button does, or null while it waits.
  final VoidCallback? run;

  /// The button's focus.
  final FocusNode? actionFocus;

  @override
  Widget build(BuildContext context) {
    final c = EmberColors.of(context);
    final (ink, strong, fill, line) = switch (tone) {
      SharingTone.neutral => (
        c.inkSecondary,
        c.ink,
        c.raised,
        c.hairlineStrong,
      ),
      SharingTone.warning => (c.warnInk, c.warnStrong, c.warnBg, c.warnLine),
      SharingTone.error => (c.errInk, c.errInk, c.errBg, c.errLine),
    };
    final text = EmberType.body.copyWith(fontSize: 12.5, color: ink);
    final phone = SettingsPhoneControls.active(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: line),
        borderRadius: BorderRadius.circular(EmberRadius.l),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              tone == SharingTone.neutral
                  ? Icons.info_outline
                  : Icons.warning_amber_outlined,
              size: 16,
              color: ink,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  container: true,
                  liveRegion: live,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: EmberType.control.copyWith(color: strong),
                      ),
                      if (detail case final detail?) Text(detail, style: text),
                    ],
                  ),
                ),
                if (action case final action?)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: OutlinedButton(
                      focusNode: actionFocus,
                      onPressed: run,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ink,
                        disabledForegroundColor: ink.withValues(alpha: .45),
                        side: BorderSide(color: ink),
                        textStyle: EmberType.control.copyWith(fontSize: 12),
                        minimumSize: Size(0, phone ? sharingTouch : 24),
                        padding: EdgeInsets.symmetric(
                          horizontal: phone ? 16 : 10,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(action),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The height of a control on a phone.
const double sharingTouch = 44;

/// A text button in the accent colour, as wide as its words.
final class SharingLink extends StatelessWidget {
  /// Creates the button.
  const SharingLink(
    this.text, {
    required this.onPressed,
    this.focusNode,
    super.key,
  });

  /// Its words.
  final String text;

  /// What it does.
  final VoidCallback onPressed;

  /// Its focus.
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => TextButton(
    focusNode: focusNode,
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: EmberColors.of(context).accentText,
      textStyle: EmberType.control.copyWith(fontSize: 12),
      padding: EdgeInsets.zero,
      minimumSize: Size(
        0,
        SettingsPhoneControls.active(context) ? sharingTouch : 20,
      ),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    child: Text(text),
  );
}

/// A small fact beside a name, never a control.
final class SharingTag extends StatelessWidget {
  /// Creates the tag.
  const SharingTag(this.text, {super.key});

  /// Its word.
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = EmberColors.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 20),
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(
        color: c.raised,
        border: Border.all(color: c.hairlineStrong),
        borderRadius: BorderRadius.circular(EmberRadius.s),
      ),
      child: Text(text, style: EmberType.label.copyWith(color: c.inkSecondary)),
    );
  }
}

/// The bordered panel around a table, a list or a form section.
final class SharingPanel extends StatelessWidget {
  /// Creates the panel.
  const SharingPanel({
    required this.child,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  /// What it holds.
  final Widget child;

  /// The space inside the border.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = EmberColors.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: c.panel,
        border: Border.all(color: c.hairline),
        borderRadius: BorderRadius.circular(EmberRadius.l),
      ),
      child: child,
    );
  }
}

/// A panel with a serif line, a sentence and perhaps one button.
final class SharingEmpty extends StatelessWidget {
  /// Creates the panel.
  const SharingEmpty({
    required this.title,
    required this.detail,
    this.action,
    super.key,
  });

  /// What is missing.
  final String title;

  /// What that means.
  final String detail;

  /// The way out.
  final Widget? action;

  @override
  Widget build(BuildContext context) => SharingPanel(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(title, style: EmberType.title),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 516),
          child: Text(detail, style: sharingQuiet(context)),
        ),
        if (action case final action?)
          Padding(padding: const EdgeInsets.only(top: 10), child: action),
      ],
    ),
  );
}

/// The square of a box, which says nothing to a screen reader.
final class SharingTick extends StatelessWidget {
  /// Creates the square. A [fixed] one can't be changed here.
  const SharingTick({required this.value, this.fixed = false, super.key});

  /// Whether it holds a tick.
  final bool value;

  /// Whether it only informs.
  final bool fixed;

  @override
  Widget build(BuildContext context) {
    final c = EmberColors.of(context);
    final (fill, line, tick) = fixed
        ? (c.press, c.inkTertiary, c.ink)
        : (c.ink, c.ink, c.canvas);
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: value ? fill : null,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: value ? line : c.inkTertiary, width: 1.5),
      ),
      child: value ? Icon(Icons.check, size: 13, color: tick) : null,
    );
  }
}

/// A box with a tick, a name and perhaps a muted line.
final class SharingBox extends StatefulWidget {
  /// Creates the box. Without [onChanged] it waits.
  const SharingBox({
    required this.label,
    required this.value,
    required this.onChanged,
    this.detail,
    this.focusNode,
    super.key,
  });

  /// Its name.
  final String label;

  /// What the name means.
  final String? detail;

  /// Whether it is ticked.
  final bool value;

  /// Takes the new value.
  final ValueChanged<bool>? onChanged;

  /// Its focus.
  final FocusNode? focusNode;

  @override
  State<SharingBox> createState() => _SharingBoxState();
}

class _SharingBoxState extends State<SharingBox> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = EmberColors.of(context);
    final phone = SettingsPhoneControls.active(context);
    final change = widget.onChanged;
    final toggle = change == null ? null : () => change(!widget.value);
    return Semantics(
      container: true,
      excludeSemantics: true,
      checked: widget.value,
      enabled: toggle != null,
      label: [widget.label, ?widget.detail].join('. '),
      onTap: toggle,
      child: FocusableActionDetector(
        focusNode: widget.focusNode,
        enabled: toggle != null,
        mouseCursor: toggle == null
            ? SystemMouseCursors.forbidden
            : SystemMouseCursors.click,
        onShowFocusHighlight: (on) => setState(() => _focused = on),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              toggle?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: toggle,
          child: Container(
            constraints: BoxConstraints(
              minHeight: phone ? sharingTouch : 34,
              minWidth: double.infinity,
            ),
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: ShapeDecoration(
              shape: EmberFocusBorder(
                radius: EmberRadius.s,
                focus: c.focus,
                placement: EmberRingPlacement.inside,
                ring: _focused ? 1 : 0,
              ),
            ),
            child: Opacity(
              opacity: toggle == null ? .45 : 1,
              child: Row(
                crossAxisAlignment: phone
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: phone ? 0 : 1, right: 12),
                    child: SharingTick(value: widget.value),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(widget.label, style: EmberType.body),
                        if (widget.detail case final detail?)
                          Text(
                            detail,
                            style: sharingMuted(context).copyWith(fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What changes, kind by kind.
final class SharingChanges extends StatelessWidget {
  /// Creates the list.
  const SharingChanges(this.changes, this.names, {super.key});

  /// The changes.
  final List<SharingChange> changes;

  /// The groups that they name.
  final SharingNames names;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        for (final change in changes)
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(change.kind.label(l), style: sharingStrong(context)),
                for (final line in sharingLines(l, change, names))
                  Text(line, style: sharingQuiet(context)),
              ],
            ),
          ),
      ],
    );
  }
}

/// A muted line that stands in for a list on its way.
final class SharingLoadingLine extends StatelessWidget {
  /// Creates the line, which is announced once.
  const SharingLoadingLine(this.text, {super.key});

  /// What is on its way.
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: Text(text, style: sharingMuted(context)),
  );
}

/// Announces [words] with [row], the first row of a part that has arrived.
Widget sharingArrived(String? words, Widget row) => words == null
    ? row
    : Semantics(
        container: true,
        explicitChildNodes: true,
        liveRegion: true,
        label: words,
        child: row,
      );

/// [start] and, at the other end of the line, [end].
///
/// With large text [end] goes under it.
final class SharingEnds extends StatelessWidget {
  /// Creates the line.
  const SharingEnds({required this.start, this.end, super.key});

  /// What the line is about.
  final Widget start;

  /// Its command, when it has one.
  final Widget? end;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(10) > 13
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [start, ?end],
        )
      : Row(
          spacing: 8,
          children: [
            Expanded(child: start),
            ?end,
          ],
        );
}

/// Gives text without its own tracking the tracking of the type tokens.
///
/// The Material text styles below the app's theme widen small text.
final class SharingTracking extends StatelessWidget {
  /// Creates the scope around [child].
  const SharingTracking({required this.child, super.key});

  /// A page or the contents of a dialog.
  final Widget child;

  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
    style: const TextStyle(letterSpacing: 0),
    child: child,
  );
}
