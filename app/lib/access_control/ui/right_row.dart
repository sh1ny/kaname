import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/ui/settings_screen.dart';
import 'sharing_parts.dart';

/// The space inside a panel of rights.
const rightsPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 14);

/// The rights of one area, in the order of the server's list.
final class RightArea extends StatelessWidget {
  /// Creates the block.
  const RightArea(this.name, this.rows, {super.key});

  /// The area's name.
  final String name;

  /// Its rights, each a [RightRow] with its meaning for a screen reader.
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => SharingTracking(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 6),
          child: Text(
            name,
            style: EmberType.label.copyWith(
              color: EmberColors.of(context).inkTertiary,
            ),
          ),
        ),
        ...rows,
      ],
    ),
  );
}

/// The look of one right: a box, its name and what it covers.
///
/// A null [value] is a lost reply and shows a question mark. A [fixed] right
/// can't be changed here.
final class RightRow extends StatelessWidget {
  /// Creates the row.
  const RightRow({
    required this.label,
    required this.detail,
    required this.value,
    this.fixed = false,
    super.key,
  });

  /// The right's name.
  final String label;

  /// What it covers.
  final String detail;

  /// Whether it is given.
  final bool? value;

  /// Whether it belongs to the group for good.
  final bool fixed;

  @override
  Widget build(BuildContext context) {
    final phone = SettingsPhoneControls.active(context);
    return SharingTracking(
      child: Container(
        constraints: BoxConstraints(minHeight: phone ? sharingTouch : 34),
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: phone
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: phone ? 0 : 1, right: 12),
              child: SizedBox.square(
                dimension: 18,
                child: switch (value) {
                  null => const Center(child: Text('?')),
                  final value => SharingTick(value: value, fixed: fixed),
                },
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: EmberType.body),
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
    );
  }
}
