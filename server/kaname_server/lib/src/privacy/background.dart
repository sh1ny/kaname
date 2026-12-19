part of 'privacy_scope.dart';

/// The background jobs and maintenance that may start a generic run (design
/// D2 rule 15, D8).
enum BackgroundJob {
  /// The affiliation sweep and the first-known lookup.
  affiliationSweep,

  /// The call log's receipt pruning.
  callLogPrune,

  /// The expired-session and search-window pruning.
  sessionPrune,
}

/// The right to start a generic [Internal.run].
///
/// The privacy module gives one only to a registered [BackgroundJob] when it
/// starts. Request code never holds one: the bypass check fails a
/// `BackgroundWork` in an endpoint, a route handler or a function that takes
/// a session from one.
final class BackgroundWork {
  const BackgroundWork._(this.job);

  /// Starts [job], which the privacy module registered.
  factory BackgroundWork.start(BackgroundJob job) => BackgroundWork._(job);

  /// The job this work belongs to.
  final BackgroundJob job;

  /// Opens the end state [sealed] holds.
  ///
  /// Only the operational end states in [operationalEnds] open: values with
  /// no personal field, such as a sweep's [SweepEnd]. Throws an
  /// [ArgumentError] for any other type or an own-account read (D14).
  T end<T>(Sealed<T> sealed) {
    final name = '${sealed._value.runtimeType}';
    if (sealed._ownRead || !operationalEnds.contains(name)) {
      throw ArgumentError.value(name, 'sealed', 'not an operational end');
    }
    return sealed._value;
  }
}

/// How an affiliation sweep ended (design D8).
///
/// It holds no personal field, so [BackgroundWork.end] opens it.
enum SweepEnd {
  /// Every selected batch was attempted and none reported an issue.
  completed,

  /// Every selected batch was attempted and at least one reported an issue.
  completedWithIssues,

  /// Shutdown cut the traversal short.
  interrupted,
}

/// What one pruning run removed.
///
/// It holds a count of removed rows and no personal field, so
/// [BackgroundWork.end] opens it. [removed] is `null` when the run found its
/// state unusable and removed nothing.
final class PrunedBatch {
  /// A batch that removed [removed] rows.
  const PrunedBatch(this.removed);

  /// A batch that could not run.
  const PrunedBatch.unavailable() : removed = null;

  /// The rows the run removed, or `null` when it could not run.
  final int? removed;
}

/// The generic run for background jobs and maintenance (design D8).
abstract final class Internal {
  /// Runs [body] for [work] and seals its result.
  ///
  /// The [Opener] [body] receives holds no transaction: a long job that
  /// calls EVE must not hold one open. Each store step runs in its own short
  /// transaction through [Opener.step]. Anything that escapes [body] is
  /// logged under [reason] with its category and type name, never its
  /// message, and thrown as [InternalRunFailed]; its `afterWrite` says
  /// whether a step had passed [Opener.beginWrite].
  static Future<Sealed<T>> run<T>(
    BackgroundWork work,
    Session session,
    String reason,
    Future<T> Function(Opener open) body,
  ) async {
    final open = Opener._background(session);
    try {
      return Sealed._(await body(open));
    } on Object catch (error) {
      session.log(
        '$reason: run failed (${work.job.name}, '
        '${_category(error).name}, ${error.runtimeType})',
        level: LogLevel.warning,
      );
      throw InternalRunFailed(afterWrite: open._wrote);
    } finally {
      open._close();
    }
  }
}
