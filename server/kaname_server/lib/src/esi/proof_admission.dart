/// A proof deadline read against a clock (design D8).
///
/// A proof-authorized write checks it between its steps and ends without
/// committing when the proof has expired. It replaces a function parameter,
/// which a function holding an `Opener` cannot take.
final class ProofAdmission {
  /// Admits work until [deadline], read from [now].
  const ProofAdmission(this._deadline, this._now);

  final DateTime _deadline;
  final DateTime Function() _now;

  /// The clock's current time.
  DateTime now() => _now();

  /// Whether the proof is still fresh.
  bool call() => _now().isBefore(_deadline);
}
