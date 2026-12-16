import 'package:kaname_client/kaname_client.dart';

import '../data/account_types.dart';

/// What is known on this computer. Control does not imply active reading.
enum CardReading {
  unavailable,
  blocked,
  blockedHere,
  blockedNever,
  other,
  local,
  localPaused,
  localBlocked,
  localRejected,
  taking,
  stopping,
  stopped,
  unfinished,
  parking,
  parkingEmpty,
  unassigned,
  disabled,
  noApproval,
  drift,
  rejected,
  server;

  /// An EVE or policy decision that the pilot can revisit directly.
  bool get asksAgain =>
      this == rejected || this == localRejected || this == drift;

  /// Project a server fact and a matched local observation, not a solo selection.
  static CardReading of(OrderedCharacter card, LocalReading? evidence) {
    final info = card.reading;
    if (info == null || evidence?.phase == LocalPhase.inaccessible) {
      return unavailable;
    }
    final local = evidence?.phase;
    if (!card.blocked) {
      if (local == LocalPhase.taking) return taking;
      if (local == LocalPhase.stopping) return stopping;
      if (local == LocalPhase.stopped) return stopped;
    }
    if (info.phase == 'deviceReserved') {
      if (evidence == null ||
          evidence.assignment?.toString() != info.generation) {
        return other;
      }
      if (card.blocked) return blockedHere;
      return switch (local) {
        LocalPhase.active => CardReading.local,
        LocalPhase.blocked => localBlocked,
        LocalPhase.reserved when evidence.needsApproval => localRejected,
        LocalPhase.reserved when evidence.revision.isOdd => unfinished,
        LocalPhase.reserved => localPaused,
        _ => other,
      };
    }
    if (card.blocked) {
      return info.phase == 'unassigned' ? blockedNever : blocked;
    }
    if (info.phase == 'toDevice') {
      return info.permission == 'none' || info.permission == 'consent'
          ? parkingEmpty
          : parking;
    }
    if (info.phase == 'unassigned') return unassigned;
    if (info.policy == 'disabled' || info.policy == 'unavailable') {
      return disabled;
    }
    if (info.needsRenewal) return rejected;
    if (info.canRead) return server;
    if (info.permission == 'renew' || info.permission == 'saved') return drift;
    return noApproval;
  }
}
