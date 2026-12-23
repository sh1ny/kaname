/// What a run records about each step.
library;

/// The outcome of one step.
final class StepResult {
  /// Creates a result.
  const StepResult({
    required this.label,
    required this.title,
    required this.passed,
    required this.milliseconds,
    this.error,
    this.details = const {},
  });

  /// Reads a result that [toJson] wrote.
  factory StepResult.fromJson(Map<String, Object?> json) => switch (json) {
    {
      'step': final String label,
      'title': final String title,
      'passed': final bool passed,
      'milliseconds': final num milliseconds,
      'details': final Map<String, Object?> details,
    } =>
      StepResult(
        label: label,
        title: title,
        passed: passed,
        milliseconds: milliseconds.toInt(),
        error: json['error'] as String?,
        details: details,
      ),
    _ => throw FormatException('Not a step result: $json'),
  };

  /// The step's name in the design.
  final String label;

  /// What the step checks.
  final String title;

  /// Whether every check of the step passed.
  final bool passed;

  /// How long the step took. No check depends on it.
  final int milliseconds;

  /// Why the step failed.
  final String? error;

  /// What the step observed.
  final Map<String, Object?> details;

  /// The result as JSON.
  Map<String, Object?> toJson() => {
    'step': label,
    'title': title,
    'passed': passed,
    'milliseconds': milliseconds,
    if (error != null) 'error': error,
    'details': details,
  };
}

/// What the program under test reports about one run of one candidate.
///
/// The host adds what the program cannot know, such as the commit.
Map<String, Object?> runReport({
  required String candidate,
  required String buildMode,
  required Map<String, Object?> device,
  required List<StepResult> steps,
}) => {
  'candidate': candidate,
  'buildMode': buildMode,
  'device': device,
  'steps': [for (final step in steps) step.toJson()],
};

/// A check that did not hold.
final class CheckFailed implements Exception {
  /// Creates a failure that says what was wrong.
  const CheckFailed(this.message);

  /// What was wrong.
  final String message;

  @override
  String toString() => message;
}

/// Throws a [CheckFailed] with [message] unless [holds].
void check(bool holds, String message) {
  if (!holds) throw CheckFailed(message);
}
