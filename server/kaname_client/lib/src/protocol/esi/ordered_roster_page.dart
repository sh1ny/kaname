/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:kaname_client/src/protocol/protocol.dart' as _i7wvxdxe;
import 'package:serverpod_client/serverpod_client.dart' as _isc;

import '../esi/ordered_character.dart' as _ihxb3b8g;
import '../esi/ordered_roster_status.dart' as _iffvo33z;
import '../esi/organisation_label.dart' as _ifvzce8n;
import '../esi/roster_access.dart' as _i9kjpkcb;

abstract class OrderedRosterPage
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  OrderedRosterPage._({
    required this.status,
    this.main,
    this.signing,
    required this.characters,
    this.total,
    this.renewals,
    this.next,
    this.access,
    this.labels,
    this.labelRequest,
  });

  factory OrderedRosterPage({
    required _iffvo33z.OrderedRosterStatus status,
    _ihxb3b8g.OrderedCharacter? main,
    _ihxb3b8g.OrderedCharacter? signing,
    required List<_ihxb3b8g.OrderedCharacter> characters,
    int? total,
    int? renewals,
    String? next,
    _i9kjpkcb.RosterAccess? access,
    List<_ifvzce8n.OrganisationLabel>? labels,
    String? labelRequest,
  }) = _OrderedRosterPageImpl;

  factory OrderedRosterPage.fromJson(Map<String, dynamic> jsonSerialization) {
    return OrderedRosterPage(
      status: _iffvo33z.OrderedRosterStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      main: jsonSerialization['main'] == null
          ? null
          : _i7wvxdxe.Protocol().deserialize<_ihxb3b8g.OrderedCharacter>(
              jsonSerialization['main'],
            ),
      signing: jsonSerialization['signing'] == null
          ? null
          : _i7wvxdxe.Protocol().deserialize<_ihxb3b8g.OrderedCharacter>(
              jsonSerialization['signing'],
            ),
      characters: _i7wvxdxe.Protocol()
          .deserialize<List<_ihxb3b8g.OrderedCharacter>>(
            jsonSerialization['characters'],
          ),
      total: jsonSerialization['total'] as int?,
      renewals: jsonSerialization['renewals'] as int?,
      next: jsonSerialization['next'] as String?,
      access: jsonSerialization['access'] == null
          ? null
          : _i7wvxdxe.Protocol().deserialize<_i9kjpkcb.RosterAccess>(
              jsonSerialization['access'],
            ),
      labels: jsonSerialization['labels'] == null
          ? null
          : _i7wvxdxe.Protocol().deserialize<List<_ifvzce8n.OrganisationLabel>>(
              jsonSerialization['labels'],
            ),
      labelRequest: jsonSerialization['labelRequest'] as String?,
    );
  }

  _iffvo33z.OrderedRosterStatus status;

  _ihxb3b8g.OrderedCharacter? main;

  _ihxb3b8g.OrderedCharacter? signing;

  List<_ihxb3b8g.OrderedCharacter> characters;

  int? total;

  int? renewals;

  String? next;

  _i9kjpkcb.RosterAccess? access;

  List<_ifvzce8n.OrganisationLabel>? labels;

  String? labelRequest;

  /// Returns a shallow copy of this [OrderedRosterPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  OrderedRosterPage copyWith({
    _iffvo33z.OrderedRosterStatus? status,
    _ihxb3b8g.OrderedCharacter? main = const _UndefinedOrderedRosterPage$main(),
    _ihxb3b8g.OrderedCharacter? signing =
        const _UndefinedOrderedRosterPage$main(),
    List<_ihxb3b8g.OrderedCharacter>? characters,
    int? total,
    int? renewals,
    String? next,
    _i9kjpkcb.RosterAccess? access = const _UndefinedOrderedRosterPage$access(),
    List<_ifvzce8n.OrganisationLabel>? labels =
        const _isc.$UndefinedList<_ifvzce8n.OrganisationLabel>(),
    String? labelRequest,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'OrderedRosterPage',
      'status': status.toJson(),
      if (main != null) 'main': main?.toJson(),
      if (signing != null) 'signing': signing?.toJson(),
      'characters': characters.toJson(valueToJson: (v) => v.toJson()),
      if (total != null) 'total': total,
      if (renewals != null) 'renewals': renewals,
      if (next != null) 'next': next,
      if (access != null) 'access': access?.toJson(),
      if (labels != null)
        'labels': labels?.toJson(valueToJson: (v) => v.toJson()),
      if (labelRequest != null) 'labelRequest': labelRequest,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'OrderedRosterPage',
      'status': status.toJson(),
      if (main != null) 'main': main?.toJsonForProtocol(),
      if (signing != null) 'signing': signing?.toJsonForProtocol(),
      'characters': characters.toJson(
        valueToJson: (v) => v.toJsonForProtocol(),
      ),
      if (total != null) 'total': total,
      if (renewals != null) 'renewals': renewals,
      if (next != null) 'next': next,
      if (access != null) 'access': access?.toJsonForProtocol(),
      if (labels != null)
        'labels': labels?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (labelRequest != null) 'labelRequest': labelRequest,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedOrderedRosterPage$main extends _isc.UndefinedSentinel
    implements _ihxb3b8g.OrderedCharacter {
  const _UndefinedOrderedRosterPage$main();
}

class _UndefinedOrderedRosterPage$access extends _isc.UndefinedSentinel
    implements _i9kjpkcb.RosterAccess {
  const _UndefinedOrderedRosterPage$access();
}

class _OrderedRosterPageImpl extends OrderedRosterPage {
  _OrderedRosterPageImpl({
    required _iffvo33z.OrderedRosterStatus status,
    _ihxb3b8g.OrderedCharacter? main,
    _ihxb3b8g.OrderedCharacter? signing,
    required List<_ihxb3b8g.OrderedCharacter> characters,
    int? total,
    int? renewals,
    String? next,
    _i9kjpkcb.RosterAccess? access,
    List<_ifvzce8n.OrganisationLabel>? labels,
    String? labelRequest,
  }) : super._(
         status: status,
         main: main,
         signing: signing,
         characters: characters,
         total: total,
         renewals: renewals,
         next: next,
         access: access,
         labels: labels,
         labelRequest: labelRequest,
       );

  /// Returns a shallow copy of this [OrderedRosterPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  OrderedRosterPage copyWith({
    _iffvo33z.OrderedRosterStatus? status,
    _ihxb3b8g.OrderedCharacter? main = const _UndefinedOrderedRosterPage$main(),
    _ihxb3b8g.OrderedCharacter? signing =
        const _UndefinedOrderedRosterPage$main(),
    List<_ihxb3b8g.OrderedCharacter>? characters,
    Object? total = _Undefined,
    Object? renewals = _Undefined,
    Object? next = _Undefined,
    _i9kjpkcb.RosterAccess? access = const _UndefinedOrderedRosterPage$access(),
    List<_ifvzce8n.OrganisationLabel>? labels =
        const _isc.$UndefinedList<_ifvzce8n.OrganisationLabel>(),
    Object? labelRequest = _Undefined,
  }) {
    return OrderedRosterPage(
      status: status ?? this.status,
      main: main is _isc.UndefinedSentinel ? this.main?.copyWith() : main,
      signing: signing is _isc.UndefinedSentinel
          ? this.signing?.copyWith()
          : signing,
      characters:
          characters ?? this.characters.map((e0) => e0.copyWith()).toList(),
      total: total is int? ? total : this.total,
      renewals: renewals is int? ? renewals : this.renewals,
      next: next is String? ? next : this.next,
      access: access is _isc.UndefinedSentinel
          ? this.access?.copyWith()
          : access,
      labels: labels is _isc.UndefinedSentinel
          ? this.labels?.map((e0) => e0.copyWith()).toList()
          : labels,
      labelRequest: labelRequest is String? ? labelRequest : this.labelRequest,
    );
  }
}
