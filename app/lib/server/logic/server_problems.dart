/// The server's problems, as the status bar counts them.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import '../../l10n/generated/app_localizations.dart';

import '../../settings/settings_sections.dart';
import '../../shell/logic/problems.dart';
import 'server_status.dart';

/// The server's problems, from its last settled status.
///
/// A check in progress is [Checking], which drops an earlier [Unreachable];
/// so this notifier listens to [serverStatusProvider], replaces its problems
/// on every settled status and keeps them through [Checking]. A problem
/// therefore stays counted while a check runs and leaves only when the check
/// answers that it is fixed. [serverStatusProvider] stays the only source of
/// truth: this holds only what it last derived from it. Like that provider it
/// lives for the app run, so a rebuilt status bar does not reset it.
final serverProblemsProvider =
    NotifierProvider<ServerProblemsNotifier, List<ShellProblem>>(
      ServerProblemsNotifier.new,
    );

/// Derives [serverProblemsProvider] from [serverStatusProvider].
class ServerProblemsNotifier extends Notifier<List<ShellProblem>> {
  @override
  List<ShellProblem> build() {
    ref.listen(serverStatusProvider, (_, next) {
      if (_settled(next) case final problems?) state = problems;
    });
    return _settled(ref.read(serverStatusProvider)) ?? const [];
  }
}

/// The problems [status] reports, or null while a check runs.
List<ShellProblem>? _settled(ServerStatus status) => switch (status) {
  Checking() => null,
  NotConfigured() => const [],
  InvalidAddress() => const [_invalid],
  Unreachable() => const [_unreachable],
  Connected(:final report) =>
    report.postgres == DependencyStatus.up &&
            report.redis == DependencyStatus.up
        ? const []
        : const [_degraded],
};

const _unreachable = ShellProblem(
  id: 'server.unreachable',
  message: _unreachableMessage,
  location: serverSectionLocation,
);

const _invalid = ShellProblem(
  id: 'server.invalid-address',
  message: _invalidMessage,
  location: serverSectionLocation,
);

const _degraded = ShellProblem(
  id: 'server.degraded',
  message: _degradedMessage,
  location: serverSectionLocation,
);

String _unreachableMessage(AppLocalizations l10n) =>
    l10n.problemServerUnreachable;
String _invalidMessage(AppLocalizations l10n) => l10n.problemServerInvalid;
String _degradedMessage(AppLocalizations l10n) => l10n.problemServerDegraded;
