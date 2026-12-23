/// The fixed data of the workload, and the contents each step should leave.
///
/// Every value comes from a row number, so the whole expected database is
/// known before a check reads it.
library;

import 'store.dart';

/// How many records version 1 of the database holds.
const int recordCount = 500;

/// How many rows each static-data build has.
const int staticRowCount = 50000;

/// How many outbox entries each of the two writers adds.
const int entriesPerWriter = 100;

/// How many records a page has.
const int pageSize = 100;

/// The owner whose records the page query reads.
const int pageOwner = 1;

/// The steps of the workload, in their order.
enum SpikeStep {
  /// Upgrades a version 1 database.
  w1('W1', 'Schema upgrade keeps the rows'),

  /// Saves an edit with its outbox entry.
  w2('W2', 'Edit and outbox entry are saved together or not at all'),

  /// Saves unusual text.
  w3('W3', 'Quotes, emoji, an empty string and null come back unchanged'),

  /// Reads a page.
  w4('W4', 'A filtered page has the exact IDs in order'),

  /// Replaces the active static-data build.
  w5('W5', 'Readers see one complete static-data build'),

  /// Writes from two places at once.
  w6('W6', 'Two writers lose and damage nothing'),

  /// Reopens the database.
  w7('W7', 'Everything is there after reopening'),

  /// Watches a query while the same connection writes.
  w8('W8', 'A watched query reports a new entry'),

  /// Watches a query while the second writer writes.
  w8b('W8b', "A watched query reports the second writer's entry"),

  /// Measures. It has no pass mark.
  timings('timings', 'Timings');

  const SpikeStep(this.label, this.title);

  /// The step's name in the design.
  final String label;

  /// What the step checks.
  final String title;

  /// The step called [label].
  static SpikeStep parse(String label) =>
      values.firstWhere((step) => step.label == label);
}

/// A UUID in the shape of a UUIDv7, built from [group] and [number].
String spikeUuid(int group, int number) {
  String hex(int value, int width) =>
      value.toRadixString(16).padLeft(width, '0');
  return '01940000-${hex(group, 4)}-7000-8000-${hex(number, 12)}';
}

/// A time that differs for each [number], down to the millisecond.
DateTime spikeTime(int number) =>
    DateTime.utc(2026).add(Duration(milliseconds: number * 61007));

/// Record [number], from 0 to [recordCount] - 1.
SpikeRecord recordOf(int number) => SpikeRecord(
  id: spikeUuid(1, number),
  owner: number % 3,
  version: 1 + number % 5,
  // Spreads the times over the records, so that newest first differs from the
  // order of insertion. 193 and 500 have no common factor.
  updatedAt: spikeTime(number * 193 % recordCount),
  deletedAt: number % 10 == 0 ? spikeTime(recordCount + number) : null,
  title: 'Record $number',
  body: number % 4 == 0 ? null : 'Body of record $number',
);

/// Every version 1 record.
List<SpikeRecord> versionOneRecords() => [
  for (var n = 0; n < recordCount; n++) recordOf(n),
];

const _editedNumber = 7;

/// The record that W2 edits, after the edit.
SpikeRecord editedRecord({String title = 'Edited offline'}) {
  final before = recordOf(_editedNumber);
  return SpikeRecord(
    id: before.id,
    owner: before.owner,
    version: before.version + 1,
    updatedAt: spikeTime(2000),
    title: title,
    body: before.body,
    note: 'Added in version 2',
  );
}

/// An entry of [writer] in the outbox.
OutboxEntry outboxEntryOf(String writer, int number) => OutboxEntry(
  entryId: spikeUuid(0x100 + writer.codeUnitAt(0), number),
  recordId: spikeUuid(1, number % recordCount),
  writer: writer,
  payload: '{"writer":"$writer","number":$number}',
  createdAt: spikeTime(3000 + number),
);

/// The entries that [writer] adds in W6.
List<OutboxEntry> writerEntries(String writer) => [
  for (var n = 0; n < entriesPerWriter; n++) outboxEntryOf(writer, n),
];

/// The outbox entry of W2.
final OutboxEntry editEntry = outboxEntryOf('edit', _editedNumber);

/// The entry that must leave no trace in W2.
final OutboxEntry droppedEntry = outboxEntryOf('dropped', _editedNumber);

/// The entry added in W8.
final OutboxEntry watchedEntry = outboxEntryOf('watch', 0);

/// The entry added by the second writer in W8b.
final OutboxEntry otherWatchedEntry = outboxEntryOf('watch', 1);

/// The records of W3.
final List<SpikeRecord> textRecords = [
  for (final (number, (title, body)) in const [
    ("It's a \"quoted\" \\ title; -- not a comment", 'line one\nline two'),
    ('Emoji \u{1F680}\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467} and 要', ''),
    ('', null),
  ].indexed)
    SpikeRecord(
      id: spikeUuid(2, number),
      owner: 9,
      version: 1,
      updatedAt: spikeTime(4000 + number),
      title: title,
      body: body,
      note: body,
    ),
];

/// The rows of build [buildId].
List<StaticRow> buildRows(int buildId, [int count = staticRowCount]) => [
  for (var type = 0; type < count; type++)
    StaticRow(buildId, type, 'Type $type of build $buildId'),
];

/// The whole contents of a database.
final class SpikeContents {
  /// Creates contents from their parts.
  const SpikeContents({
    required this.records,
    required this.outbox,
    required this.staticRows,
    required this.activeBuildId,
  });

  /// Reads everything in [store].
  static Future<SpikeContents> read(SpikeStore store) async => SpikeContents(
    records: await store.records(),
    outbox: await store.outbox(),
    staticRows: await store.staticRows(),
    activeBuildId: await store.activeBuildId(),
  );

  /// What the database should hold once the steps in [applied] have passed.
  factory SpikeContents.after(Set<SpikeStep> applied) {
    final edited = applied.contains(SpikeStep.w2);
    return SpikeContents(
      records: [
        for (final record in versionOneRecords())
          if (edited && record.id == editedRecord().id)
            editedRecord()
          else
            record,
        if (applied.contains(SpikeStep.w3)) ...textRecords,
      ],
      outbox: [
        if (edited) editEntry,
        if (applied.contains(SpikeStep.w6)) ...[
          ...writerEntries('a'),
          ...writerEntries('b'),
        ],
        if (applied.contains(SpikeStep.w8)) watchedEntry,
        if (applied.contains(SpikeStep.w8b)) otherWatchedEntry,
      ],
      staticRows: [
        if (applied.contains(SpikeStep.w5)) ...[
          ...buildRows(1),
          ...buildRows(2),
        ],
      ],
      activeBuildId: applied.contains(SpikeStep.w5) ? 2 : null,
    );
  }

  /// Every record.
  final List<SpikeRecord> records;

  /// Every outbox entry.
  final List<OutboxEntry> outbox;

  /// Every static row.
  final List<StaticRow> staticRows;

  /// The active build.
  final int? activeBuildId;

  /// Writes these contents to the empty [store].
  Future<void> writeTo(SpikeStore store) async {
    await store.insertRecords(records);
    for (final entry in outbox) {
      await store.addOutboxEntry(entry);
    }
    final builds = {for (final row in staticRows) row.buildId}.toList()..sort();
    for (final build in builds) {
      await store.importBuild(build, [
        for (final row in staticRows)
          if (row.buildId == build) row,
      ]);
    }
  }

  List<String> _lines() => [
    for (final record in records) record.line,
    for (final entry in outbox) entry.line,
    for (final row in staticRows) row.line,
    'active build $activeBuildId',
  ];

  /// How [actual] differs from these contents, or `null` if it does not.
  ///
  /// Rows may come in any order, but each must be there exactly once.
  String? difference(SpikeContents actual) =>
      lineDifference(_lines(), actual._lines());
}

/// How [actual] differs from [expected] when order does not count, or `null`.
String? lineDifference(List<String> expected, List<String> actual) {
  final counts = <String, int>{};
  for (final line in expected) {
    counts[line] = (counts[line] ?? 0) + 1;
  }
  final unexpected = <String>[];
  for (final line in actual) {
    final left = counts[line] ?? 0;
    if (left == 0) {
      unexpected.add(line);
    } else {
      counts[line] = left - 1;
    }
  }
  final missing = [
    for (final MapEntry(:key, :value) in counts.entries)
      if (value > 0) key,
  ];
  if (missing.isEmpty && unexpected.isEmpty) return null;
  return '${missing.length} rows missing, ${unexpected.length} unexpected; '
      'first missing: ${missing.firstOrNull}; '
      'first unexpected: ${unexpected.firstOrNull}';
}
