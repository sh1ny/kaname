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
import 'package:kaname_server/src/generated/access_control/access_assignment_kind.dart'
    as _i9bh764f;
import 'package:kaname_server/src/generated/access_control/group_role.dart'
    as _itx84ei4;
import 'package:kaname_server/src/generated/access_control/install_policy_kind.dart'
    as _ibm954w7;
import 'package:kaname_server/src/generated/esi/esi_call_log_cursor.dart'
    as _izoszn5i;
import 'package:kaname_server/src/generated/future_calls.dart' as _ibdqg5o2;
import 'package:kaname_server/src/generated/static_data/setting_revision.dart'
    as _isqu85ty;
import 'package:serverpod/serverpod.dart' as _is;

import '../access_control/access_control_endpoint.dart' as _iwk4mzda;
import '../esi/esi_call_log_endpoint.dart' as _icvsz6ul;
import '../esi/member_account_endpoint.dart' as _io3a41qd;
import '../esi/member_roster_endpoint.dart' as _ile8f1kt;
import '../health/health_endpoint.dart' as _id9paj9q;
import '../static_data/static_data_admin_endpoint.dart' as _i18bqoi9;
import '../static_data/static_data_endpoint.dart' as _ije194qr;
export 'future_calls.dart' show ServerpodFutureCallsGetter;

class Endpoints extends _is.EndpointDispatch {
  @override
  void initializeEndpoints(_is.Server server) {
    initializeOwnEndpoints(server);
  }

  @override
  void initializeOwnEndpoints(_is.Server server) {
    var endpoints = <String, _is.Endpoint>{
      'accessControl': _iwk4mzda.AccessControlEndpoint()
        ..initialize(server, 'accessControl', null),
      'esiCallLog': _icvsz6ul.EsiCallLogEndpoint()
        ..initialize(server, 'esiCallLog', null),
      'memberAccount': _io3a41qd.MemberAccountEndpoint()
        ..initialize(server, 'memberAccount', null),
      'memberRoster': _ile8f1kt.MemberRosterEndpoint()
        ..initialize(server, 'memberRoster', null),
      'health': _id9paj9q.HealthEndpoint()..initialize(server, 'health', null),
      'staticDataAdmin': _i18bqoi9.StaticDataAdminEndpoint()
        ..initialize(server, 'staticDataAdmin', null),
      'staticData': _ije194qr.StaticDataEndpoint()
        ..initialize(server, 'staticData', null),
    };
    connectors['accessControl'] = _is.EndpointConnector(
      name: 'accessControl',
      endpoint: endpoints['accessControl']!,
      methodConnectors: {
        'summary': _is.MethodConnector(
          name: 'summary',
          params: {},
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .summary(session),
        ),
        'installedPolicy': _is.MethodConnector(
          name: 'installedPolicy',
          params: {
            'kind': _is.ParameterDescription(
              name: 'kind',
              type: _is.getType<_ibm954w7.InstallPolicyKind>(),
              nullable: false,
            ),
            'after': _is.ParameterDescription(
              name: 'after',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .installedPolicy(session, params['kind'], params['after']),
        ),
        'affiliationSweep': _is.MethodConnector(
          name: 'affiliationSweep',
          params: {},
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .affiliationSweep(session),
        ),
        'groupIndex': _is.MethodConnector(
          name: 'groupIndex',
          params: {
            'groupId': _is.ParameterDescription(
              name: 'groupId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'after': _is.ParameterDescription(
              name: 'after',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .groupIndex(session, params['groupId'], params['after']),
        ),
        'groupPeople': _is.MethodConnector(
          name: 'groupPeople',
          params: {
            'groupId': _is.ParameterDescription(
              name: 'groupId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'role': _is.ParameterDescription(
              name: 'role',
              type: _is.getType<_itx84ei4.GroupRole>(),
              nullable: false,
            ),
            'after': _is.ParameterDescription(
              name: 'after',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .groupPeople(
                    session,
                    params['groupId'],
                    params['role'],
                    params['after'],
                  ),
        ),
        'groupSearch': _is.MethodConnector(
          name: 'groupSearch',
          params: {
            'groupId': _is.ParameterDescription(
              name: 'groupId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'role': _is.ParameterDescription(
              name: 'role',
              type: _is.getType<_itx84ei4.GroupRole>(),
              nullable: false,
            ),
            'admin': _is.ParameterDescription(
              name: 'admin',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'query': _is.ParameterDescription(
              name: 'query',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .groupSearch(
                    session,
                    params['groupId'],
                    params['role'],
                    params['admin'],
                    params['query'],
                  ),
        ),
        'groupCreate': _is.MethodConnector(
          name: 'groupCreate',
          params: {
            'label': _is.ParameterDescription(
              name: 'label',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'request': _is.ParameterDescription(
              name: 'request',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'revision': _is.ParameterDescription(
              name: 'revision',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .groupCreate(
                    session,
                    params['label'],
                    params['request'],
                    params['revision'],
                  ),
        ),
        'groupRename': _is.MethodConnector(
          name: 'groupRename',
          params: {
            'groupId': _is.ParameterDescription(
              name: 'groupId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'label': _is.ParameterDescription(
              name: 'label',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'revision': _is.ParameterDescription(
              name: 'revision',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .groupRename(
                    session,
                    params['groupId'],
                    params['label'],
                    params['revision'],
                  ),
        ),
        'groupRight': _is.MethodConnector(
          name: 'groupRight',
          params: {
            'groupId': _is.ParameterDescription(
              name: 'groupId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'right': _is.ParameterDescription(
              name: 'right',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'enabled': _is.ParameterDescription(
              name: 'enabled',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'revision': _is.ParameterDescription(
              name: 'revision',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .groupRight(
                    session,
                    params['groupId'],
                    params['right'],
                    params['enabled'],
                    params['revision'],
                  ),
        ),
        'groupArchive': _is.MethodConnector(
          name: 'groupArchive',
          params: {
            'groupId': _is.ParameterDescription(
              name: 'groupId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'revision': _is.ParameterDescription(
              name: 'revision',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .groupArchive(session, params['groupId'], params['revision']),
        ),
        'groupCheck': _is.MethodConnector(
          name: 'groupCheck',
          params: {
            'groupId': _is.ParameterDescription(
              name: 'groupId',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'request': _is.ParameterDescription(
              name: 'request',
              type: _is.getType<String?>(),
              nullable: true,
            ),
            'revision': _is.ParameterDescription(
              name: 'revision',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .groupCheck(
                    session,
                    params['groupId'],
                    params['request'],
                    params['revision'],
                  ),
        ),
        'groupAssignment': _is.MethodConnector(
          name: 'groupAssignment',
          params: {
            'groupId': _is.ParameterDescription(
              name: 'groupId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'role': _is.ParameterDescription(
              name: 'role',
              type: _is.getType<_itx84ei4.GroupRole>(),
              nullable: false,
            ),
            'admin': _is.ParameterDescription(
              name: 'admin',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'add': _is.ParameterDescription(
              name: 'add',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'reference': _is.ParameterDescription(
              name: 'reference',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'revision': _is.ParameterDescription(
              name: 'revision',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .groupAssignment(
                    session,
                    params['groupId'],
                    params['role'],
                    params['admin'],
                    params['add'],
                    params['reference'],
                    params['revision'],
                  ),
        ),
        'groupAssignmentCheck': _is.MethodConnector(
          name: 'groupAssignmentCheck',
          params: {
            'groupId': _is.ParameterDescription(
              name: 'groupId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'role': _is.ParameterDescription(
              name: 'role',
              type: _is.getType<_itx84ei4.GroupRole>(),
              nullable: false,
            ),
            'admin': _is.ParameterDescription(
              name: 'admin',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'add': _is.ParameterDescription(
              name: 'add',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'reference': _is.ParameterDescription(
              name: 'reference',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'revision': _is.ParameterDescription(
              name: 'revision',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .groupAssignmentCheck(
                    session,
                    params['groupId'],
                    params['role'],
                    params['admin'],
                    params['add'],
                    params['reference'],
                    params['revision'],
                  ),
        ),
        'groups': _is.MethodConnector(
          name: 'groups',
          params: {
            'after': _is.ParameterDescription(
              name: 'after',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .groups(session, params['after']),
        ),
        'assignments': _is.MethodConnector(
          name: 'assignments',
          params: {
            'groupId': _is.ParameterDescription(
              name: 'groupId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'kind': _is.ParameterDescription(
              name: 'kind',
              type: _is.getType<_i9bh764f.AccessAssignmentKind>(),
              nullable: false,
            ),
            'after': _is.ParameterDescription(
              name: 'after',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .assignments(
                    session,
                    params['groupId'],
                    params['kind'],
                    params['after'],
                  ),
        ),
        'create': _is.MethodConnector(
          name: 'create',
          params: {
            'label': _is.ParameterDescription(
              name: 'label',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'grants': _is.ParameterDescription(
              name: 'grants',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .create(session, params['label'], params['grants']),
        ),
        'edit': _is.MethodConnector(
          name: 'edit',
          params: {
            'groupId': _is.ParameterDescription(
              name: 'groupId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'label': _is.ParameterDescription(
              name: 'label',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'grants': _is.ParameterDescription(
              name: 'grants',
              type: _is.getType<List<String>>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .edit(
                    session,
                    params['groupId'],
                    params['label'],
                    params['grants'],
                  ),
        ),
        'archive': _is.MethodConnector(
          name: 'archive',
          params: {
            'groupId': _is.ParameterDescription(
              name: 'groupId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .archive(session, params['groupId']),
        ),
        'setMember': _is.MethodConnector(
          name: 'setMember',
          params: {
            'groupId': _is.ParameterDescription(
              name: 'groupId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'accountId': _is.ParameterDescription(
              name: 'accountId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'assigned': _is.ParameterDescription(
              name: 'assigned',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .setMember(
                    session,
                    params['groupId'],
                    params['accountId'],
                    params['assigned'],
                  ),
        ),
        'setManager': _is.MethodConnector(
          name: 'setManager',
          params: {
            'groupId': _is.ParameterDescription(
              name: 'groupId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'accountId': _is.ParameterDescription(
              name: 'accountId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'assigned': _is.ParameterDescription(
              name: 'assigned',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .setManager(
                    session,
                    params['groupId'],
                    params['accountId'],
                    params['assigned'],
                  ),
        ),
        'setAdministrator': _is.MethodConnector(
          name: 'setAdministrator',
          params: {
            'accountId': _is.ParameterDescription(
              name: 'accountId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'assigned': _is.ParameterDescription(
              name: 'assigned',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['accessControl'] as _iwk4mzda.AccessControlEndpoint)
                  .setAdministrator(
                    session,
                    params['accountId'],
                    params['assigned'],
                  ),
        ),
      },
    );
    connectors['esiCallLog'] = _is.EndpointConnector(
      name: 'esiCallLog',
      endpoint: endpoints['esiCallLog']!,
      methodConnectors: {
        'ownRows': _is.MethodConnector(
          name: 'ownRows',
          params: {
            'after': _is.ParameterDescription(
              name: 'after',
              type: _is.getType<_izoszn5i.EsiCallLogCursor?>(),
              nullable: true,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['esiCallLog'] as _icvsz6ul.EsiCallLogEndpoint).ownRows(
                session,
                params['after'],
              ),
        ),
        'routeCounts': _is.MethodConnector(
          name: 'routeCounts',
          params: {},
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['esiCallLog'] as _icvsz6ul.EsiCallLogEndpoint)
                  .routeCounts(session),
        ),
      },
    );
    connectors['memberAccount'] = _is.EndpointConnector(
      name: 'memberAccount',
      endpoint: endpoints['memberAccount']!,
      methodConnectors: {
        'makeMain': _is.MethodConnector(
          name: 'makeMain',
          params: {
            'characterId': _is.ParameterDescription(
              name: 'characterId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['memberAccount'] as _io3a41qd.MemberAccountEndpoint)
                  .makeMain(session, params['characterId']),
        ),
        'unlinkCharacter': _is.MethodConnector(
          name: 'unlinkCharacter',
          params: {
            'characterId': _is.ParameterDescription(
              name: 'characterId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'revision': _is.ParameterDescription(
              name: 'revision',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'assignmentGeneration': _is.ParameterDescription(
              name: 'assignmentGeneration',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'phase': _is.ParameterDescription(
              name: 'phase',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'removePermissions': _is.ParameterDescription(
              name: 'removePermissions',
              type: _is.getType<bool>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['memberAccount'] as _io3a41qd.MemberAccountEndpoint)
                  .unlinkCharacter(
                    session,
                    params['characterId'],
                    params['revision'],
                    params['assignmentGeneration'],
                    params['phase'],
                    params['removePermissions'],
                  ),
        ),
        'chooseMain': _is.MethodConnector(
          name: 'chooseMain',
          params: {
            'characterId': _is.ParameterDescription(
              name: 'characterId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'revision': _is.ParameterDescription(
              name: 'revision',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'expectedMain': _is.ParameterDescription(
              name: 'expectedMain',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['memberAccount'] as _io3a41qd.MemberAccountEndpoint)
                  .chooseMain(
                    session,
                    params['characterId'],
                    params['revision'],
                    params['expectedMain'],
                  ),
        ),
        'removeCharacter': _is.MethodConnector(
          name: 'removeCharacter',
          params: {
            'characterId': _is.ParameterDescription(
              name: 'characterId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'revision': _is.ParameterDescription(
              name: 'revision',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'assignmentGeneration': _is.ParameterDescription(
              name: 'assignmentGeneration',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'phase': _is.ParameterDescription(
              name: 'phase',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'removePermissions': _is.ParameterDescription(
              name: 'removePermissions',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'expectedMain': _is.ParameterDescription(
              name: 'expectedMain',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'rank': _is.ParameterDescription(
              name: 'rank',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'remainingRank': _is.ParameterDescription(
              name: 'remainingRank',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'remainingName': _is.ParameterDescription(
              name: 'remainingName',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['memberAccount'] as _io3a41qd.MemberAccountEndpoint)
                  .removeCharacter(
                    session,
                    params['characterId'],
                    params['revision'],
                    params['assignmentGeneration'],
                    params['phase'],
                    params['removePermissions'],
                    params['expectedMain'],
                    params['rank'],
                    params['remainingRank'],
                    params['remainingName'],
                  ),
        ),
      },
    );
    connectors['memberRoster'] = _is.EndpointConnector(
      name: 'memberRoster',
      endpoint: endpoints['memberRoster']!,
      methodConnectors: {
        'page': _is.MethodConnector(
          name: 'page',
          params: {
            'after': _is.ParameterDescription(
              name: 'after',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['memberRoster'] as _ile8f1kt.MemberRosterEndpoint)
                  .page(session, params['after']),
        ),
        'ordered': _is.MethodConnector(
          name: 'ordered',
          params: {
            'after': _is.ParameterDescription(
              name: 'after',
              type: _is.getType<String?>(),
              nullable: true,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['memberRoster'] as _ile8f1kt.MemberRosterEndpoint)
                  .ordered(session, params['after']),
        ),
        'labels': _is.MethodConnector(
          name: 'labels',
          params: {
            'reference': _is.ParameterDescription(
              name: 'reference',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['memberRoster'] as _ile8f1kt.MemberRosterEndpoint)
                  .labels(session, params['reference']),
        ),
      },
    );
    connectors['health'] = _is.EndpointConnector(
      name: 'health',
      endpoint: endpoints['health']!,
      methodConnectors: {
        'check': _is.MethodConnector(
          name: 'check',
          params: {},
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['health'] as _id9paj9q.HealthEndpoint).check(session),
        ),
      },
    );
    connectors['staticDataAdmin'] = _is.EndpointConnector(
      name: 'staticDataAdmin',
      endpoint: endpoints['staticDataAdmin']!,
      methodConnectors: {
        'updateNow': _is.MethodConnector(
          name: 'updateNow',
          params: {
            'operationId': _is.ParameterDescription(
              name: 'operationId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['staticDataAdmin']
                      as _i18bqoi9.StaticDataAdminEndpoint)
                  .updateNow(session, params['operationId']),
        ),
        'rollBack': _is.MethodConnector(
          name: 'rollBack',
          params: {
            'operationId': _is.ParameterDescription(
              name: 'operationId',
              type: _is.getType<String>(),
              nullable: false,
            ),
            'expectedRevision': _is.ParameterDescription(
              name: 'expectedRevision',
              type: _is.getType<int>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['staticDataAdmin']
                      as _i18bqoi9.StaticDataAdminEndpoint)
                  .rollBack(
                    session,
                    params['operationId'],
                    params['expectedRevision'],
                  ),
        ),
        'setAutoUpdate': _is.MethodConnector(
          name: 'setAutoUpdate',
          params: {
            'value': _is.ParameterDescription(
              name: 'value',
              type: _is.getType<bool>(),
              nullable: false,
            ),
            'expectedRevision': _is.ParameterDescription(
              name: 'expectedRevision',
              type: _is.getType<_isqu85ty.SettingRevision>(),
              nullable: false,
            ),
            'writeId': _is.ParameterDescription(
              name: 'writeId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['staticDataAdmin']
                      as _i18bqoi9.StaticDataAdminEndpoint)
                  .setAutoUpdate(
                    session,
                    params['value'],
                    params['expectedRevision'],
                    params['writeId'],
                  ),
        ),
      },
    );
    connectors['staticData'] = _is.EndpointConnector(
      name: 'staticData',
      endpoint: endpoints['staticData']!,
      methodConnectors: {
        'status': _is.MethodConnector(
          name: 'status',
          params: {},
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['staticData'] as _ije194qr.StaticDataEndpoint).status(
                session,
              ),
        ),
        'operation': _is.MethodConnector(
          name: 'operation',
          params: {
            'operationId': _is.ParameterDescription(
              name: 'operationId',
              type: _is.getType<String>(),
              nullable: false,
            ),
          },
          call: (_is.Session session, Map<String, dynamic> params) async =>
              (endpoints['staticData'] as _ije194qr.StaticDataEndpoint)
                  .operation(session, params['operationId']),
        ),
        'bundleAnnouncements': _is.MethodStreamConnector(
          name: 'bundleAnnouncements',
          params: {},
          streamParams: {},
          returnType: _is.MethodStreamReturnType.streamType,
          call:
              (
                _is.Session session,
                Map<String, dynamic> params,
                Map<String, Stream> streamParams,
              ) => (endpoints['staticData'] as _ije194qr.StaticDataEndpoint)
                  .bundleAnnouncements(session),
        ),
      },
    );
  }

  @override
  _is.FutureCallDispatch? get futureCalls {
    return _ibdqg5o2.FutureCalls();
  }
}
