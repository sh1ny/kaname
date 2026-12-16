import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../static_data/logic/static_data_notifier.dart';
import '../../static_data/logic/static_data_state.dart';
import '../logic/app_version.dart';
import '../logic/section_requests.dart';
import '../settings_sections.dart';
import 'settings_keys.dart';
import 'settings_row.dart';
import 'settings_section.dart';

/// The About section: the app version and the way to the licence page.
///
/// The licence page is a route under Settings, so the browser's back button
/// and the page's back control both return here.
class AboutSection extends ConsumerStatefulWidget {
  /// Creates the section.
  const AboutSection({super.key});

  @override
  ConsumerState<AboutSection> createState() => _AboutSectionState();
}

class _AboutSectionState extends ConsumerState<AboutSection> {
  final _licences = FocusNode();

  @override
  void dispose() {
    _licences.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(settingsSectionRequestProvider, (_, next) {
      if (next?.toString() != aboutLicencesFocus) return;
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (mounted &&
              _licences.context != null &&
              GoRouter.of(context)
                      .routerDelegate
                      .currentConfiguration
                      .uri
                      .path ==
                  aboutPath) {
            _licences.requestFocus();
          }
        })
        ..scheduleFrame();
    });
    final l10n = AppLocalizations.of(context);
    final colors = EmberColors.of(context);
    return SettingsSection(
      key: SettingsKeys.about,
      title: l10n.appTitle,
      children: [
        SettingsRow(
          key: SettingsKeys.appVersion,
          label: l10n.aboutVersionLabel,
          value: ref.watch(appVersionProvider),
        ),
        SettingsRow(
          label: l10n.settingsDeviceGameData,
          value: switch (ref.watch(staticDataProvider)) {
            BundleReady(:final identity) => l10n.sdBuild(identity.build),
            NoBundle() => l10n.sdNoneYet,
          },
        ),
        Semantics(
          link: true,
          child: Material(
            type: MaterialType.transparency,
            child: ListTile(
              key: SettingsKeys.licences,
              focusNode: _licences,
              contentPadding: EdgeInsets.zero,
              onTap: () => context.go(licencesPath),
              title: Text(
                l10n.aboutLicences,
                style: EmberType.uiHeading.copyWith(color: colors.ink),
              ),
              subtitle: Text(l10n.settingsLicenceHint),
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
        ),
      ],
    );
  }
}
