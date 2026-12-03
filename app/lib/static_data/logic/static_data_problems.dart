/// The game data's problems, as the status bar counts them.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../settings/settings_sections.dart';
import '../../shell/logic/problems.dart';
import 'static_data_notifier.dart';
import 'static_data_state.dart';

/// The game data's problems, worked out from [staticDataProvider].
///
/// "App update needed" holds while the app has no bundle for that reason or
/// keeps an older bundle with that notice. "Refused" holds only while the
/// app has no usable game data because a download was refused, through the
/// retry of that same bundle too, until a bundle is in use, the last
/// download ends another way, or a different bundle is announced and starts
/// downloading; a refused replacement while the older bundle
/// stays in use is not a problem, since search still works and the sync
/// retries it.
final staticDataProblemsProvider = Provider<List<ShellProblem>>(
  (ref) => switch (ref.watch(staticDataProvider)) {
    NoBundle(reason: BundleRefusedReason()) => const [_refused],
    NoBundle(
      reason: Downloading(),
      :final announced?,
      lastDownload: DownloadFailed(
        reason: DownloadFailure.refused,
        :final build,
      ),
    )
        when build == announced.build =>
      const [_refused],
    NoBundle(reason: AppUpdateNeededReason()) ||
    BundleReady(notice: AppUpdateNeeded()) => const [_update],
    NoBundle() || BundleReady() => const [],
  },
);

const _update = ShellProblem(
  id: 'game-data.app-update',
  message: _updateMessage,
  location: gameDataSectionLocation,
);

const _refused = ShellProblem(
  id: 'game-data.refused',
  message: _refusedMessage,
  location: gameDataSectionLocation,
);

String _updateMessage(AppLocalizations l10n) => l10n.problemGameDataUpdate;
String _refusedMessage(AppLocalizations l10n) => l10n.problemGameDataRefused;
