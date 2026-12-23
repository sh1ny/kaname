/// Hands a report from a device to the host through the test's output.
///
/// The output is the one channel that every device has.
library;

import 'dart:convert';

const _marker = 'STORE_SPIKE_REPORT';

// Android cuts log lines at about 4000 bytes.
const _chunkLength = 900;

/// The lines to print for [report].
List<String> reportLines(Map<String, Object?> report) {
  final encoded = base64.encode(utf8.encode(jsonEncode(report)));
  final count = (encoded.length / _chunkLength).ceil();
  return [
    for (var i = 0; i < count; i++)
      '$_marker ${report['candidate']} ${i + 1}/$count '
          '${encoded.substring(i * _chunkLength, i + 1 == count ? null : (i + 1) * _chunkLength)}',
  ];
}

/// Collects the reports from a program's output.
final class ReportReader {
  static final _line = RegExp(
    '$_marker (\\w+) (\\d+)/(\\d+) ([A-Za-z0-9+/=]+)',
  );

  final _chunks = <String, Map<int, String>>{};
  final _counts = <String, int>{};

  /// Takes in one [line]. Returns whether it was part of a report.
  bool add(String line) {
    final match = _line.firstMatch(line);
    if (match == null) return false;
    final candidate = match[1]!;
    _chunks.putIfAbsent(candidate, () => {})[int.parse(match[2]!)] = match[4]!;
    _counts[candidate] = int.parse(match[3]!);
    return true;
  }

  /// The complete reports by candidate. One with a missing part is left out.
  Map<String, Map<String, Object?>> get reports => {
    for (final MapEntry(key: candidate, value: count) in _counts.entries)
      if (_chunks[candidate]!.length == count)
        candidate: jsonDecode(
          utf8.decode(
            base64.decode(
              [for (var i = 1; i <= count; i++) _chunks[candidate]![i]].join(),
            ),
          ),
        ) as Map<String, Object?>,
  };
}
