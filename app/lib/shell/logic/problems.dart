/// The problems the status bar counts (design D6, D11).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../../l10n/generated/app_localizations.dart';
import '../../server/logic/server_problems.dart';
import '../../static_data/logic/static_data_problems.dart';

/// One problem the app knows about: something wrong now, and where it is
/// fixed.
///
/// Carried constraint C10: a problem cannot be dismissed or snoozed. It
/// leaves only when its source stops reporting it, so the status bar never
/// hides a state that still holds.
final class ShellProblem {
  /// Creates a problem.
  const ShellProblem({
    required this.id,
    required this.message,
    required this.location,
  });

  /// A stable id, the same for as long as the problem holds.
  final String id;

  /// The problem in one sentence.
  final String Function(AppLocalizations l10n) message;

  /// Where it is fixed: a location in the app, such as a Settings section.
  final String location;

  @override
  bool operator ==(Object other) =>
      other is ShellProblem && other.id == id && other.location == location;

  @override
  int get hashCode => Object.hash(id, location);

  @override
  String toString() => 'ShellProblem($id → $location)';
}

/// The problem sources, in the order their problems are listed.
///
/// Each feature that knows of problems adds its source here, from its own
/// `logic/` folder.
final List<ProviderListenable<List<ShellProblem>>> shellProblemSources = [
  serverProblemsProvider,
  staticDataProblemsProvider,
];

/// Every problem the app knows about now, in source order.
///
/// Carried constraint C5: problems are worked out from live state, never
/// stored. Each source reports its current problems and this provider only
/// combines them, so a fixed problem leaves with the next state change of
/// its source and no feature has to remember to remove one.
final shellProblemsProvider = Provider<List<ShellProblem>>(
  (ref) => [for (final source in shellProblemSources) ...ref.watch(source)],
);
