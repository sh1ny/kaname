import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../data/theme_choice.dart';
import '../logic/theme_choice_notifier.dart';
import 'settings_keys.dart';
import 'settings_section.dart';

/// The Appearance section: the System, Dark or Light choice.
///
/// A choice applies at once. When it could not be stored, a non-blocking
/// message says so; the choice still applies until the app closes.
class AppearanceSection extends ConsumerWidget {
  /// Creates the section.
  const AppearanceSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final choice = ref.watch(themeChoiceProvider);

    return SettingsSection(
      key: SettingsKeys.appearance,
      title: l10n.settingsTheme,
      children: [
        Text(l10n.settingsThemeSystemHint),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: EmberSegmentedControl<ThemeChoice>(
            semanticLabel: l10n.themeChoiceLabel,
            value: choice,
            onChanged: ref.read(themeChoiceProvider.notifier).select,
            segments: [
              for (final option in ThemeChoice.values)
                EmberSegment(
                  value: option,
                  key: SettingsKeys.themeOption(option),
                  label: switch (option) {
                    ThemeChoice.system => l10n.themeSystem,
                    ThemeChoice.dark => l10n.themeDark,
                    ThemeChoice.light => l10n.themeLight,
                  },
                ),
            ],
          ),
        ),
        if (ref.watch(themeSaveFailedProvider))
          Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.themeNotSaved),
                Text(l10n.settingsThemeRunOnly),
              ],
            ),
          ),
      ],
    );
  }
}
