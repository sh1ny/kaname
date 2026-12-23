/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: dead_code, unnecessary_type_check

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'package:serverpod_database/serverpod_database.dart' as _isd;

import 'spike_active_build.dart' as _i4hwtqjb;
import 'spike_outbox_entry.dart' as _iefs6si5;
import 'spike_record.dart' as _i0jbwh3g;
import 'spike_static_row.dart' as _ixyaswho;
export 'spike_active_build.dart';
export 'spike_outbox_entry.dart';
export 'spike_record.dart';
export 'spike_static_row.dart';
export 'client.dart';

class Protocol extends _isd.DatabaseSerializationManager
    implements _isd.DatabaseProtocolDeserializationProvider {
  Protocol._();

  factory Protocol() => _instance;

  static final Protocol _instance = Protocol._();

  @override
  _isc.ProtocolDeserialization get deserializationMetadata =>
      _isc.ProtocolDeserialization.cached(
        this,
        types: const [
          _isc.getType<_i4hwtqjb.SpikeActiveBuild>,
          _isc.getType<_iefs6si5.SpikeOutboxRow>,
          _isc.getType<_i0jbwh3g.SpikeRecordRow>,
          _isc.getType<_ixyaswho.SpikeStaticRow>,
          _isc.getType<_i4hwtqjb.SpikeActiveBuild?>,
          _isc.getType<_iefs6si5.SpikeOutboxRow?>,
          _isc.getType<_i0jbwh3g.SpikeRecordRow?>,
          _isc.getType<_ixyaswho.SpikeStaticRow?>,
        ],
        modules: const [],
        classNames: const [
          'SpikeActiveBuild',
          'SpikeOutboxRow',
          'SpikeRecordRow',
          'SpikeStaticRow',
        ],
      );

  static List<_isd.TableDefinition> get targetTableDefinitions =>
      _ownTableDefinitions;

  static List<_isd.TableDefinition> get _ownTableDefinitions => [
    _isd.TableDefinition(
      name: 'spike_active_build',
      dartName: 'SpikeActiveBuild',
      schema: 'public',
      module: 'kaname_store_spike',
      columns: [
        _isd.ColumnDefinition(
          name: 'id',
          columnType: _isd.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isd.ColumnDefinition(
          name: 'buildId',
          columnType: _isd.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
      ],
      foreignKeys: [],
      indexes: [],
      managed: true,
    ),
    _isd.TableDefinition(
      name: 'spike_outbox',
      dartName: 'SpikeOutboxRow',
      schema: 'public',
      module: 'kaname_store_spike',
      columns: [
        _isd.ColumnDefinition(
          name: 'id',
          columnType: _isd.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isd.ColumnDefinition(
          name: 'entryId',
          columnType: _isd.ColumnType.uuid,
          isNullable: false,
          dartType: 'UuidValue',
        ),
        _isd.ColumnDefinition(
          name: 'recordId',
          columnType: _isd.ColumnType.uuid,
          isNullable: false,
          dartType: 'UuidValue',
        ),
        _isd.ColumnDefinition(
          name: 'writer',
          columnType: _isd.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isd.ColumnDefinition(
          name: 'payload',
          columnType: _isd.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isd.ColumnDefinition(
          name: 'createdAt',
          columnType: _isd.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isd.IndexDefinition(
          indexName: 'spike_outbox_entry_idx',
          tableSpace: null,
          elements: [
            _isd.IndexElementDefinition(
              type: _isd.IndexElementDefinitionType.column,
              definition: 'entryId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isd.TableDefinition(
      name: 'spike_record',
      dartName: 'SpikeRecordRow',
      schema: 'public',
      module: 'kaname_store_spike',
      columns: [
        _isd.ColumnDefinition(
          name: 'id',
          columnType: _isd.ColumnType.uuid,
          isNullable: false,
          dartType: 'UuidValue',
          columnDefault: 'random_v7',
        ),
        _isd.ColumnDefinition(
          name: 'owner',
          columnType: _isd.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isd.ColumnDefinition(
          name: 'version',
          columnType: _isd.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isd.ColumnDefinition(
          name: 'updatedAt',
          columnType: _isd.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isd.ColumnDefinition(
          name: 'deletedAt',
          columnType: _isd.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isd.ColumnDefinition(
          name: 'title',
          columnType: _isd.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isd.ColumnDefinition(
          name: 'body',
          columnType: _isd.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isd.ColumnDefinition(
          name: 'note',
          columnType: _isd.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isd.IndexDefinition(
          indexName: 'spike_record_owner_idx',
          tableSpace: null,
          elements: [
            _isd.IndexElementDefinition(
              type: _isd.IndexElementDefinitionType.column,
              definition: 'owner',
            ),
            _isd.IndexElementDefinition(
              type: _isd.IndexElementDefinitionType.column,
              definition: 'updatedAt',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isd.TableDefinition(
      name: 'spike_static_row',
      dartName: 'SpikeStaticRow',
      schema: 'public',
      module: 'kaname_store_spike',
      columns: [
        _isd.ColumnDefinition(
          name: 'id',
          columnType: _isd.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isd.ColumnDefinition(
          name: 'buildId',
          columnType: _isd.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isd.ColumnDefinition(
          name: 'typeId',
          columnType: _isd.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isd.ColumnDefinition(
          name: 'name',
          columnType: _isd.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isd.IndexDefinition(
          indexName: 'spike_static_row_build_idx',
          tableSpace: null,
          elements: [
            _isd.IndexElementDefinition(
              type: _isd.IndexElementDefinitionType.column,
              definition: 'buildId',
            ),
            _isd.IndexElementDefinition(
              type: _isd.IndexElementDefinitionType.column,
              definition: 'typeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
  ];

  static String? getClassNameFromObjectJson(dynamic data) =>
      _isc.ProtocolDeserialization.readClassName(data);

  @override
  T deserialize<T>(dynamic data, [Type? t]) {
    t ??= T;
    final rawDataClassName = _isc.ProtocolDeserialization.readClassName(data);
    final dataClassName = rawDataClassName;
    if (dataClassName != null && dataClassName != getClassNameForType(t)) {
      try {
        return deserializeByClassName({
          'className': dataClassName,
          'data': data,
        });
      } on _isc.DeserializationClassNameNotFoundException catch (_) {
        // If the className is not recognized (e.g., older client receiving
        // data with a new subtype), fall back to deserializing without the
        // className, using the expected type T.
      }
    }

    if (t == _i4hwtqjb.SpikeActiveBuild) {
      return _i4hwtqjb.SpikeActiveBuild.fromJson(data) as T;
    }
    if (t == _iefs6si5.SpikeOutboxRow) {
      return _iefs6si5.SpikeOutboxRow.fromJson(data) as T;
    }
    if (t == _i0jbwh3g.SpikeRecordRow) {
      return _i0jbwh3g.SpikeRecordRow.fromJson(data) as T;
    }
    if (t == _ixyaswho.SpikeStaticRow) {
      return _ixyaswho.SpikeStaticRow.fromJson(data) as T;
    }
    if (t == _isc.getType<_i4hwtqjb.SpikeActiveBuild?>()) {
      return (data != null ? _i4hwtqjb.SpikeActiveBuild.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iefs6si5.SpikeOutboxRow?>()) {
      return (data != null ? _iefs6si5.SpikeOutboxRow.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_i0jbwh3g.SpikeRecordRow?>()) {
      return (data != null ? _i0jbwh3g.SpikeRecordRow.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ixyaswho.SpikeStaticRow?>()) {
      return (data != null ? _ixyaswho.SpikeStaticRow.fromJson(data) : null)
          as T;
    }
    return super.deserialize<T>(data, t);
  }

  static String? getClassNameForType(Type type) {
    return switch (type) {
      _i4hwtqjb.SpikeActiveBuild => 'SpikeActiveBuild',
      _iefs6si5.SpikeOutboxRow => 'SpikeOutboxRow',
      _i0jbwh3g.SpikeRecordRow => 'SpikeRecordRow',
      _ixyaswho.SpikeStaticRow => 'SpikeStaticRow',
      _ => null,
    };
  }

  @override
  String? getClassNameForObject(Object? data) {
    String? className = super.getClassNameForObject(data);
    if (className != null) return className;

    if (data is Map<String, dynamic> && data['__className__'] is String) {
      return (data['__className__'] as String).replaceFirst(
        'kaname_store_spike.',
        '',
      );
    }

    switch (data) {
      case _i4hwtqjb.SpikeActiveBuild():
        return 'SpikeActiveBuild';
      case _iefs6si5.SpikeOutboxRow():
        return 'SpikeOutboxRow';
      case _i0jbwh3g.SpikeRecordRow():
        return 'SpikeRecordRow';
      case _ixyaswho.SpikeStaticRow():
        return 'SpikeStaticRow';
    }
    return null;
  }

  @override
  dynamic deserializeByClassName(Map<String, dynamic> data) {
    var dataClassName = data['className'];
    if (dataClassName is! String) {
      return super.deserializeByClassName(data);
    }
    if (dataClassName == 'SpikeActiveBuild') {
      return deserialize<_i4hwtqjb.SpikeActiveBuild>(data['data']);
    }
    if (dataClassName == 'SpikeOutboxRow') {
      return deserialize<_iefs6si5.SpikeOutboxRow>(data['data']);
    }
    if (dataClassName == 'SpikeRecordRow') {
      return deserialize<_i0jbwh3g.SpikeRecordRow>(data['data']);
    }
    if (dataClassName == 'SpikeStaticRow') {
      return deserialize<_ixyaswho.SpikeStaticRow>(data['data']);
    }
    return super.deserializeByClassName(data);
  }

  @override
  _isd.Table? getTableForType(Type t) {
    switch (t) {
      case _i4hwtqjb.SpikeActiveBuild:
        return _i4hwtqjb.SpikeActiveBuild.t;
      case _iefs6si5.SpikeOutboxRow:
        return _iefs6si5.SpikeOutboxRow.t;
      case _i0jbwh3g.SpikeRecordRow:
        return _i0jbwh3g.SpikeRecordRow.t;
      case _ixyaswho.SpikeStaticRow:
        return _ixyaswho.SpikeStaticRow.t;
    }
    return null;
  }

  @override
  List<_isd.TableDefinition> getTargetTableDefinitions() =>
      targetTableDefinitions;

  @override
  List<_isd.TableDefinition> getOwnTableDefinitions() => _ownTableDefinitions;

  @override
  String getModuleName() => 'kaname_store_spike';

  /// Maps any `Record`s known to this [Protocol] to their JSON representation
  ///
  /// Throws in case the record type is not known.
  ///
  /// This method will return `null` (only) for `null` inputs.
  Map<String, dynamic>? mapRecordToJson(Record? record) {
    if (record == null) {
      return null;
    }
    throw Exception('Unsupported record type ${record.runtimeType}');
  }
}
