import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'settings_screen.dart';

/// A titled Settings section: a heading over a Shelf panel holding [children].
class SettingsSection extends StatelessWidget {
  /// Creates a section named [title] around [children].
  const SettingsSection({
    required this.title,
    required this.children,
    this.fragment,
    super.key,
  });

  /// The section's heading.
  final String title;

  /// The section's content, stacked with a 14px gap.
  final List<Widget> children;

  /// A bookmark that scrolls to and focuses the heading, when this has one.
  final String? fragment;

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    final heading = Semantics(
      header: true,
      child: Text(
        title,
        style: EmberType.uiHeading.copyWith(color: colors.ink),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        switch (fragment) {
          final fragment? => SettingsHeading(
            fragment: fragment,
            child: heading,
          ),
          null => heading,
        },
        const SizedBox(height: EmberSpace.sm),
        SettingsPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: children,
          ),
        ),
      ],
    );
  }
}

/// The bordered panel shared by Settings sections and compact setting rows.
final class SettingsPanel extends StatelessWidget {
  /// Wraps [child] in the shared Settings panel.
  const SettingsPanel({required this.child, super.key});

  /// Contents inside the panel's padding.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border.all(color: colors.hairline),
        borderRadius: BorderRadius.circular(EmberRadius.l),
      ),
      child: Padding(padding: const EdgeInsets.all(18), child: child),
    );
  }
}
