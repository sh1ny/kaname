import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../settings_sections.dart';
import 'settings_screen.dart';

/// A titled Settings section: a heading over a Shelf panel holding [children].
///
/// A section with an [id] has an address (design D10): its heading can take
/// keyboard focus, and [SettingsScreen] scrolls to it and focuses it when
/// that address is opened.
class SettingsSection extends StatelessWidget {
  /// Creates a section named [title] around [children].
  const SettingsSection({
    required this.title,
    required this.children,
    this.id,
    super.key,
  });

  /// The section's heading.
  final String title;

  /// The section's content, stacked with a 14px gap.
  final List<Widget> children;

  /// The section's address, if it has one.
  final SettingsSectionId? id;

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
        switch (id) {
          final id? => SectionHeading(id: id, child: heading),
          null => heading,
        },
        const SizedBox(height: EmberSpace.sm),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.panel,
            border: Border.all(color: colors.hairline),
            borderRadius: BorderRadius.circular(EmberRadius.l),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: children,
            ),
          ),
        ),
      ],
    );
  }
}
