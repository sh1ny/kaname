import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The same initials stand for a character in the chip, details and dialogs.
/// The adjacent accessible name already identifies the character.
final class CharacterMonogram extends StatelessWidget {
  /// Render the first and last initials at the size of the surrounding control.
  const CharacterMonogram(this.name, {required this.size, super.key});

  /// Public character name, never a numeric fallback.
  final String name;

  /// Circle diameter in logical pixels.
  final double size;

  @override
  Widget build(BuildContext context) {
    final words = name.trim().split(RegExp(r'\s+'));
    if (words.first.isEmpty) return const SizedBox.shrink();
    final initials =
        (words.first.characters.first +
                (words.length > 1 ? words.last.characters.first : ''))
            .toUpperCase();
    final colors = EmberColors.of(context);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.raised,
          shape: BoxShape.circle,
          border: Border.all(color: colors.hairline),
        ),
        padding: EdgeInsets.all(size / 12),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            initials,
            maxLines: 1,
            style: EmberType.proseSmall.copyWith(
              fontSize: size == 22 ? 10.5 : size * 0.38,
              height: 1,
              fontWeight: FontWeight.w600,
              color: colors.accentText,
            ),
          ),
        ),
      ),
    );
  }
}
