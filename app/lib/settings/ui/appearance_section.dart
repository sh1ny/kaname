import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../data/theme_choice.dart';
import '../logic/theme_choice_notifier.dart';
import 'settings_keys.dart';
import 'settings_screen.dart';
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
    final colors = EmberColors.of(context);
    final phone = SettingsPhoneControls.active(context);
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(l10n.settingsTheme, style: EmberType.uiHeading),
        ),
        Text(
          l10n.settingsThemeSystemHint,
          style: EmberType.label.copyWith(color: colors.inkSecondary),
        ),
      ],
    );
    final control = EmberSegmentedControl<ThemeChoice>(
      semanticLabel: l10n.themeChoiceLabel,
      value: choice,
      onChanged: ref.read(themeChoiceProvider.notifier).select,
      fillWidth: phone,
      optionHeight: phone
          ? SettingsPhoneControls.touchHeight
          : EmberSize.segment,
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
    );

    return SettingsPanel(
      key: SettingsKeys.appearance,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: EmberSpace.md,
        children: [
          if (phone) ...[
            label,
            control,
          ] else
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: EmberSpace.xl,
              runSpacing: EmberSpace.md,
              children: [label, control],
            ),
          if (ref.watch(themeSaveFailedProvider))
            Semantics(
              liveRegion: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.warnBg,
                  border: Border.all(color: colors.warnLine),
                  borderRadius: BorderRadius.circular(EmberRadius.m),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(EmberSpace.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: EmberSpace.sm,
                    children: [
                      Icon(
                        Icons.warning_amber_outlined,
                        size: 18,
                        color: colors.warnInk,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.themeNotSaved,
                              style: EmberType.uiHeading.copyWith(
                                color: colors.warnInk,
                              ),
                            ),
                            Text(
                              l10n.settingsThemeRunOnly,
                              style: EmberType.body.copyWith(
                                color: colors.warnInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
