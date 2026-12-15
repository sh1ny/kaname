/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: no_leading_underscores_for_local_identifiers

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _ida;
import 'dart:io' as _idi;

import 'package:kaname_server/src/generated/access_control/access_assignment_kind.dart'
    as _i9bh764f;
import 'package:kaname_server/src/generated/access_control/access_assignment_page.dart'
    as _i6gknome;
import 'package:kaname_server/src/generated/access_control/access_group_page.dart'
    as _iotf0ncp;
import 'package:kaname_server/src/generated/access_control/access_mutation.dart'
    as _ipl9f95f;
import 'package:kaname_server/src/generated/access_control/access_summary.dart'
    as _ik053024;
import 'package:kaname_server/src/generated/access_control/affiliation_sweep_report.dart'
    as _ik4fphnw;
import 'package:kaname_server/src/generated/access_control/group_people.dart'
    as _ibainqaw;
import 'package:kaname_server/src/generated/access_control/group_role.dart'
    as _itx84ei4;
import 'package:kaname_server/src/generated/access_control/group_search.dart'
    as _ie4cidtj;
import 'package:kaname_server/src/generated/access_control/install_policy_kind.dart'
    as _ibm954w7;
import 'package:kaname_server/src/generated/access_control/installed_policy_page.dart'
    as _imp4esvq;
import 'package:kaname_server/src/generated/affiliation/affiliation_first_known_args.dart'
    as _id0q6syb;
import 'package:kaname_server/src/generated/affiliation/affiliation_sweep_args.dart'
    as _ibelcfu3;
import 'package:kaname_server/src/generated/esi/esi_call_log_cursor.dart'
    as _izoszn5i;
import 'package:kaname_server/src/generated/esi/esi_call_log_page.dart'
    as _iyla48b1;
import 'package:kaname_server/src/generated/esi/esi_route_count_page.dart'
    as _ikp5wj4n;
import 'package:kaname_server/src/generated/esi/member_account_mutation.dart'
    as _im2jjw68;
import 'package:kaname_server/src/generated/esi/member_roster_page.dart'
    as _i5wyfhm0;
import 'package:kaname_server/src/generated/esi/ordered_roster_page.dart'
    as _iie3w1hs;
import 'package:kaname_server/src/generated/esi/organisation_label.dart'
    as _ir1el2qd;
import 'package:kaname_server/src/generated/future_calls.dart' as _ibdqg5o2;
import 'package:kaname_server/src/generated/health/health_report.dart'
    as _iaouzw49;
import 'package:kaname_server/src/generated/static_data/admin_answer.dart'
    as _izz9ft7x;
import 'package:kaname_server/src/generated/static_data/admin_operation_answer.dart'
    as _ilolg0lf;
import 'package:kaname_server/src/generated/static_data/bundle_announcement.dart'
    as _imyjqkwl;
import 'package:kaname_server/src/generated/static_data/setting_revision.dart'
    as _isqu85ty;
import 'package:kaname_server/src/generated/static_data/static_data_status.dart'
    as _i652fs52;
import 'package:serverpod/serverpod.dart' as _is;
import 'package:serverpod_test/serverpod_test.dart' as _ist;
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/generated/endpoints.dart';
export 'package:serverpod_test/serverpod_test_public_exports.dart';

/// Creates a new test group that takes a callback that can be used to write tests.
/// The callback has two parameters: `sessionBuilder` and `endpoints`.
/// `sessionBuilder` is used to build a `Session` object that represents the server state during an endpoint call and is used to set up scenarios.
/// `endpoints` contains all your Serverpod endpoints and lets you call them:
/// ```dart
/// withServerpod('Given Example endpoint', (sessionBuilder, endpoints) {
///   test('when calling `hello` then should return greeting', () async {
///     final greeting = await endpoints.example.hello(sessionBuilder, 'Michael');
///     expect(greeting, 'Hello Michael');
///   });
/// });
/// ```
///
/// **Configuration options**
///
/// [applyMigrations] Whether pending migrations should be applied when starting Serverpod. Defaults to `true`
///
/// [enableSessionLogging] Whether session logging should be enabled. Defaults to `false`
///
/// [ephemeralDatabase] Whether this group gets its own empty database, created when the group starts and dropped when it finishes. Defaults to `true`.
/// Set this to `false` to use the database configured for [runMode], including a previously seeded database. [configOverride] can still replace that database. The configured database is not created or dropped, so groups that share it cannot run in parallel. [rollbackDatabase] still controls whether writes inside the group are rolled back.
///
/// [rollbackDatabase] Options for when to rollback the database during the test lifecycle.
/// By default `withServerpod` does all database operations inside a transaction that is rolled back after each `test` case.
/// Just like the following enum describes, the behavior of the automatic rollbacks can be configured:
/// ```dart
/// /// Options for when to rollback the database during the test lifecycle.
/// enum RollbackDatabase {
///   /// After each test. This is the default.
///   afterEach,
///
///   /// After all tests.
///   afterAll,
///
///   /// Disable rolling back the database.
///   disabled,
/// }
/// ```
///
/// [runMode] The run mode that Serverpod should be running in. Defaults to `test`.
///
/// [serverpodLoggingMode] The logging mode used when creating Serverpod. Defaults to `ServerpodLoggingMode.normal`
///
/// [serverpodStartTimeout] The timeout to use when starting Serverpod, which connects to the database among other things. Defaults to `Duration(seconds: 120)`.
///
/// [testServerOutputMode] Options for controlling test server output during test execution. Defaults to `TestServerOutputMode.normal`.
/// ```dart
/// /// Options for controlling test server output during test execution.
/// enum TestServerOutputMode {
///   /// Default mode - only stderr is printed (stdout suppressed).
///   /// This hides normal startup/shutdown logs while preserving error messages.
///   normal,
///
///   /// All logging - both stdout and stderr are printed.
///   /// Useful for debugging when you need to see all server output.
///   verbose,
///
///   /// No logging - both stdout and stderr are suppressed.
///   /// Completely silent mode, useful when you don't want any server output.
///   silent,
/// }
/// ```
///
/// [configOverride] A function to override the server configuration. This function is called with
/// the default server configuration after it is loaded from the config/ directory
/// and before it is used to start the server. Use this to override particular
/// settings in the server configuration.
///
/// [databaseInterceptor] Optional interceptor that replaces the default database for each session.
/// See [Serverpod.databaseInterceptor] for more information.
///
/// [testGroupTagsOverride] By default Serverpod test tools tags the `withServerpod` test group with `"integration"`.
/// This is to provide a simple way to only run unit or integration tests.
/// This property allows this tag to be overridden to something else. Defaults to `['integration']`.
///
/// [experimentalFeatures] Optionally specify experimental features. See [Serverpod] for more information.
///
/// [serverDirectory] The server package directory `config/<runMode>.yaml`, `config/passwords.yaml`,
/// and `migrations/<module>/...` are resolved against. Defaults to
/// [Directory.current] at the time the test boots. Pass this when the test
/// isolate's cwd is not the server package root (e.g. running tests from a
/// workspace parent directory) so config and migrations are still loaded
/// from the right place.
@_ist.isTestGroup
void withServerpod(
  String testGroupName,
  _ist.TestClosure<TestEndpoints> testClosure, {
  bool? applyMigrations,
  _is.ServerpodConfig Function(_is.ServerpodConfig)? configOverride,
  _is.DatabaseInterceptor? databaseInterceptor,
  bool? enableSessionLogging,
  bool? ephemeralDatabase,
  _is.ExperimentalFeatures? experimentalFeatures,
  _ist.RollbackDatabase? rollbackDatabase,
  String? runMode,
  _is.RuntimeParametersListBuilder? runtimeParametersBuilder,
  _idi.Directory? serverDirectory,
  _is.ServerpodLoggingMode? serverpodLoggingMode,
  Duration? serverpodStartTimeout,
  List<String>? testGroupTagsOverride,
  _ist.TestServerOutputMode? testServerOutputMode,
}) {
  _ist.buildWithServerpod<_InternalTestEndpoints>(
    testGroupName,
    _ist.TestServerpod(
      testEndpoints: _InternalTestEndpoints(),
      endpoints: Endpoints(),
      serializationManager: Protocol(),
      runMode: runMode,
      applyMigrations: applyMigrations,
      ephemeralDatabase: ephemeralDatabase,
      isDatabaseEnabled: true,
      serverpodLoggingMode: serverpodLoggingMode,
      testServerOutputMode: testServerOutputMode,
      serverDirectory: serverDirectory,
      experimentalFeatures: experimentalFeatures,
      configOverride: configOverride,
      runtimeParametersBuilder: runtimeParametersBuilder,
      databaseInterceptor: databaseInterceptor,
    ),
    maybeRollbackDatabase: rollbackDatabase,
    maybeEnableSessionLogging: enableSessionLogging,
    maybeTestGroupTagsOverride: testGroupTagsOverride,
    maybeServerpodStartTimeout: serverpodStartTimeout,
    maybeTestServerOutputMode: testServerOutputMode,
  )(testClosure);
}

class TestEndpoints {
  late final futureCalls = _FutureCalls();

  late final _AccessControlEndpoint accessControl;

  late final _EsiCallLogEndpoint esiCallLog;

  late final _MemberAccountEndpoint memberAccount;

  late final _MemberRosterEndpoint memberRoster;

  late final _HealthEndpoint health;

  late final _StaticDataAdminEndpoint staticDataAdmin;

  late final _StaticDataEndpoint staticData;
}

class _InternalTestEndpoints extends TestEndpoints
    implements _ist.InternalTestEndpoints {
  @override
  void initialize(
    _is.SerializationManager serializationManager,
    _is.EndpointDispatch endpoints,
  ) {
    accessControl = _AccessControlEndpoint(endpoints, serializationManager);
    esiCallLog = _EsiCallLogEndpoint(endpoints, serializationManager);
    memberAccount = _MemberAccountEndpoint(endpoints, serializationManager);
    memberRoster = _MemberRosterEndpoint(endpoints, serializationManager);
    health = _HealthEndpoint(endpoints, serializationManager);
    staticDataAdmin = _StaticDataAdminEndpoint(endpoints, serializationManager);
    staticData = _StaticDataEndpoint(endpoints, serializationManager);
  }
}

class _FutureCalls {
  late final affiliationCall = _AffiliationCallFutureCall();

  late final esiCallLogPruneCall = _EsiCallLogPruneCallFutureCall();

  late final ssoSessionPruneCall = _SsoSessionPruneCallFutureCall();

  late final staticDataCheckCall = _StaticDataCheckCallFutureCall();
}

class _AccessControlEndpoint {
  _AccessControlEndpoint(this._endpointDispatch, this._serializationManager);

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<_ik053024.AccessSummary> summary(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'summary',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'summary',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ik053024.AccessSummary>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_imp4esvq.InstalledPolicyPage> installedPolicy(
    _ist.TestSessionBuilder sessionBuilder,
    _ibm954w7.InstallPolicyKind kind,
    String? after,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'installedPolicy',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'installedPolicy',
          parameters: _ist.testObjectToJson({'kind': kind, 'after': after}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_imp4esvq.InstalledPolicyPage>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ik4fphnw.AffiliationSweepReport> affiliationSweep(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'affiliationSweep',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'affiliationSweep',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ik4fphnw.AffiliationSweepReport>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iotf0ncp.AccessGroupPage> groupIndex(
    _ist.TestSessionBuilder sessionBuilder,
    String? groupId,
    String? after,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'groupIndex',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'groupIndex',
          parameters: _ist.testObjectToJson({
            'groupId': groupId,
            'after': after,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_iotf0ncp.AccessGroupPage>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ibainqaw.GroupPeople> groupPeople(
    _ist.TestSessionBuilder sessionBuilder,
    String groupId,
    _itx84ei4.GroupRole role,
    String? after,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'groupPeople',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'groupPeople',
          parameters: _ist.testObjectToJson({
            'groupId': groupId,
            'role': role,
            'after': after,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ibainqaw.GroupPeople>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ie4cidtj.GroupSearch> groupSearch(
    _ist.TestSessionBuilder sessionBuilder,
    String groupId,
    _itx84ei4.GroupRole role,
    bool admin,
    String query,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'groupSearch',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'groupSearch',
          parameters: _ist.testObjectToJson({
            'groupId': groupId,
            'role': role,
            'admin': admin,
            'query': query,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ie4cidtj.GroupSearch>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ipl9f95f.AccessMutation> groupCreate(
    _ist.TestSessionBuilder sessionBuilder,
    String label,
    String request,
    String revision,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'groupCreate',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'groupCreate',
          parameters: _ist.testObjectToJson({
            'label': label,
            'request': request,
            'revision': revision,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ipl9f95f.AccessMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ipl9f95f.AccessMutation> groupRename(
    _ist.TestSessionBuilder sessionBuilder,
    String groupId,
    String label,
    String revision,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'groupRename',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'groupRename',
          parameters: _ist.testObjectToJson({
            'groupId': groupId,
            'label': label,
            'revision': revision,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ipl9f95f.AccessMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ipl9f95f.AccessMutation> groupRight(
    _ist.TestSessionBuilder sessionBuilder,
    String groupId,
    String right,
    bool enabled,
    String revision,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'groupRight',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'groupRight',
          parameters: _ist.testObjectToJson({
            'groupId': groupId,
            'right': right,
            'enabled': enabled,
            'revision': revision,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ipl9f95f.AccessMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ipl9f95f.AccessMutation> groupArchive(
    _ist.TestSessionBuilder sessionBuilder,
    String groupId,
    String revision,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'groupArchive',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'groupArchive',
          parameters: _ist.testObjectToJson({
            'groupId': groupId,
            'revision': revision,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ipl9f95f.AccessMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ipl9f95f.AccessMutation> groupCheck(
    _ist.TestSessionBuilder sessionBuilder,
    String? groupId,
    String? request,
    String revision,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'groupCheck',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'groupCheck',
          parameters: _ist.testObjectToJson({
            'groupId': groupId,
            'request': request,
            'revision': revision,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ipl9f95f.AccessMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ipl9f95f.AccessMutation> groupAssignment(
    _ist.TestSessionBuilder sessionBuilder,
    String groupId,
    _itx84ei4.GroupRole role,
    bool admin,
    bool add,
    String reference,
    String revision,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'groupAssignment',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'groupAssignment',
          parameters: _ist.testObjectToJson({
            'groupId': groupId,
            'role': role,
            'admin': admin,
            'add': add,
            'reference': reference,
            'revision': revision,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ipl9f95f.AccessMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ipl9f95f.AccessMutation> groupAssignmentCheck(
    _ist.TestSessionBuilder sessionBuilder,
    String groupId,
    _itx84ei4.GroupRole role,
    bool admin,
    bool add,
    String reference,
    String revision,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'groupAssignmentCheck',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'groupAssignmentCheck',
          parameters: _ist.testObjectToJson({
            'groupId': groupId,
            'role': role,
            'admin': admin,
            'add': add,
            'reference': reference,
            'revision': revision,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ipl9f95f.AccessMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iotf0ncp.AccessGroupPage> groups(
    _ist.TestSessionBuilder sessionBuilder,
    String? after,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'groups',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'groups',
          parameters: _ist.testObjectToJson({'after': after}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_iotf0ncp.AccessGroupPage>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_i6gknome.AccessAssignmentPage> assignments(
    _ist.TestSessionBuilder sessionBuilder,
    String groupId,
    _i9bh764f.AccessAssignmentKind kind,
    String? after,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'assignments',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'assignments',
          parameters: _ist.testObjectToJson({
            'groupId': groupId,
            'kind': kind,
            'after': after,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_i6gknome.AccessAssignmentPage>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ipl9f95f.AccessMutation> create(
    _ist.TestSessionBuilder sessionBuilder,
    String label,
    List<String> grants,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'create',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'create',
          parameters: _ist.testObjectToJson({'label': label, 'grants': grants}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ipl9f95f.AccessMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ipl9f95f.AccessMutation> edit(
    _ist.TestSessionBuilder sessionBuilder,
    String groupId,
    String label,
    List<String> grants,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'edit',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'edit',
          parameters: _ist.testObjectToJson({
            'groupId': groupId,
            'label': label,
            'grants': grants,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ipl9f95f.AccessMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ipl9f95f.AccessMutation> archive(
    _ist.TestSessionBuilder sessionBuilder,
    String groupId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'archive',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'archive',
          parameters: _ist.testObjectToJson({'groupId': groupId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ipl9f95f.AccessMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ipl9f95f.AccessMutation> setMember(
    _ist.TestSessionBuilder sessionBuilder,
    String groupId,
    String accountId,
    bool assigned,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'setMember',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'setMember',
          parameters: _ist.testObjectToJson({
            'groupId': groupId,
            'accountId': accountId,
            'assigned': assigned,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ipl9f95f.AccessMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ipl9f95f.AccessMutation> setManager(
    _ist.TestSessionBuilder sessionBuilder,
    String groupId,
    String accountId,
    bool assigned,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'setManager',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'setManager',
          parameters: _ist.testObjectToJson({
            'groupId': groupId,
            'accountId': accountId,
            'assigned': assigned,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ipl9f95f.AccessMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ipl9f95f.AccessMutation> setAdministrator(
    _ist.TestSessionBuilder sessionBuilder,
    String accountId,
    bool assigned,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'accessControl',
            method: 'setAdministrator',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'accessControl',
          methodName: 'setAdministrator',
          parameters: _ist.testObjectToJson({
            'accountId': accountId,
            'assigned': assigned,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ipl9f95f.AccessMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _EsiCallLogEndpoint {
  _EsiCallLogEndpoint(this._endpointDispatch, this._serializationManager);

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<_iyla48b1.EsiCallLogPage> ownRows(
    _ist.TestSessionBuilder sessionBuilder,
    _izoszn5i.EsiCallLogCursor? after,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'esiCallLog',
            method: 'ownRows',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'esiCallLog',
          methodName: 'ownRows',
          parameters: _ist.testObjectToJson({'after': after}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_iyla48b1.EsiCallLogPage>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ikp5wj4n.EsiRouteCountPage> routeCounts(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'esiCallLog',
            method: 'routeCounts',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'esiCallLog',
          methodName: 'routeCounts',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ikp5wj4n.EsiRouteCountPage>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _MemberAccountEndpoint {
  _MemberAccountEndpoint(this._endpointDispatch, this._serializationManager);

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<_im2jjw68.MemberAccountMutation> makeMain(
    _ist.TestSessionBuilder sessionBuilder,
    String characterId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'memberAccount',
            method: 'makeMain',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'memberAccount',
          methodName: 'makeMain',
          parameters: _ist.testObjectToJson({'characterId': characterId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_im2jjw68.MemberAccountMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_im2jjw68.MemberAccountMutation> unlinkCharacter(
    _ist.TestSessionBuilder sessionBuilder,
    String characterId,
    String revision,
    String assignmentGeneration,
    String phase,
    bool removePermissions,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'memberAccount',
            method: 'unlinkCharacter',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'memberAccount',
          methodName: 'unlinkCharacter',
          parameters: _ist.testObjectToJson({
            'characterId': characterId,
            'revision': revision,
            'assignmentGeneration': assignmentGeneration,
            'phase': phase,
            'removePermissions': removePermissions,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_im2jjw68.MemberAccountMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_im2jjw68.MemberAccountMutation> chooseMain(
    _ist.TestSessionBuilder sessionBuilder,
    String characterId,
    String revision,
    String expectedMain,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'memberAccount',
            method: 'chooseMain',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'memberAccount',
          methodName: 'chooseMain',
          parameters: _ist.testObjectToJson({
            'characterId': characterId,
            'revision': revision,
            'expectedMain': expectedMain,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_im2jjw68.MemberAccountMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_im2jjw68.MemberAccountMutation> removeCharacter(
    _ist.TestSessionBuilder sessionBuilder,
    String characterId,
    String revision,
    String assignmentGeneration,
    String phase,
    bool removePermissions,
    String expectedMain,
    String rank,
    String remainingRank,
    String? remainingName,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'memberAccount',
            method: 'removeCharacter',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'memberAccount',
          methodName: 'removeCharacter',
          parameters: _ist.testObjectToJson({
            'characterId': characterId,
            'revision': revision,
            'assignmentGeneration': assignmentGeneration,
            'phase': phase,
            'removePermissions': removePermissions,
            'expectedMain': expectedMain,
            'rank': rank,
            'remainingRank': remainingRank,
            'remainingName': remainingName,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_im2jjw68.MemberAccountMutation>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _MemberRosterEndpoint {
  _MemberRosterEndpoint(this._endpointDispatch, this._serializationManager);

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<_i5wyfhm0.MemberRosterPage> page(
    _ist.TestSessionBuilder sessionBuilder,
    String? after,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'memberRoster',
            method: 'page',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'memberRoster',
          methodName: 'page',
          parameters: _ist.testObjectToJson({'after': after}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_i5wyfhm0.MemberRosterPage>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_iie3w1hs.OrderedRosterPage> ordered(
    _ist.TestSessionBuilder sessionBuilder,
    String? after,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'memberRoster',
            method: 'ordered',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'memberRoster',
          methodName: 'ordered',
          parameters: _ist.testObjectToJson({'after': after}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_iie3w1hs.OrderedRosterPage>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<List<_ir1el2qd.OrganisationLabel>> labels(
    _ist.TestSessionBuilder sessionBuilder,
    String reference,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'memberRoster',
            method: 'labels',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'memberRoster',
          methodName: 'labels',
          parameters: _ist.testObjectToJson({'reference': reference}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<List<_ir1el2qd.OrganisationLabel>>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _HealthEndpoint {
  _HealthEndpoint(this._endpointDispatch, this._serializationManager);

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<_iaouzw49.HealthReport> check(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'health',
            method: 'check',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'health',
          methodName: 'check',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_iaouzw49.HealthReport>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _StaticDataAdminEndpoint {
  _StaticDataAdminEndpoint(this._endpointDispatch, this._serializationManager);

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<_izz9ft7x.AdminAnswer> updateNow(
    _ist.TestSessionBuilder sessionBuilder,
    String operationId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'staticDataAdmin',
            method: 'updateNow',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'staticDataAdmin',
          methodName: 'updateNow',
          parameters: _ist.testObjectToJson({'operationId': operationId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_izz9ft7x.AdminAnswer>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_izz9ft7x.AdminAnswer> rollBack(
    _ist.TestSessionBuilder sessionBuilder,
    String operationId,
    int expectedRevision,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'staticDataAdmin',
            method: 'rollBack',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'staticDataAdmin',
          methodName: 'rollBack',
          parameters: _ist.testObjectToJson({
            'operationId': operationId,
            'expectedRevision': expectedRevision,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_izz9ft7x.AdminAnswer>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_izz9ft7x.AdminAnswer> setAutoUpdate(
    _ist.TestSessionBuilder sessionBuilder,
    bool value,
    _isqu85ty.SettingRevision expectedRevision,
    String writeId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'staticDataAdmin',
            method: 'setAutoUpdate',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'staticDataAdmin',
          methodName: 'setAutoUpdate',
          parameters: _ist.testObjectToJson({
            'value': value,
            'expectedRevision': expectedRevision,
            'writeId': writeId,
          }),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_izz9ft7x.AdminAnswer>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }
}

class _StaticDataEndpoint {
  _StaticDataEndpoint(this._endpointDispatch, this._serializationManager);

  final _is.EndpointDispatch _endpointDispatch;

  final _is.SerializationManager _serializationManager;

  _ida.Future<_i652fs52.StaticDataStatus> status(
    _ist.TestSessionBuilder sessionBuilder,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'staticData',
            method: 'status',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'staticData',
          methodName: 'status',
          parameters: _ist.testObjectToJson({}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_i652fs52.StaticDataStatus>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Future<_ilolg0lf.AdminOperationAnswer> operation(
    _ist.TestSessionBuilder sessionBuilder,
    String operationId,
  ) async {
    return _ist.callAwaitableFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'staticData',
            method: 'operation',
          );
      try {
        var _localCallContext = await _endpointDispatch.getMethodCallContext(
          createSessionCallback: (_) => _localUniqueSession,
          endpointPath: 'staticData',
          methodName: 'operation',
          parameters: _ist.testObjectToJson({'operationId': operationId}),
          serializationManager: _serializationManager,
        );
        var _localReturnValue = await (_localCallContext.method.call(
          _localUniqueSession,
          _localCallContext.arguments,
        ) as _ida.Future<_ilolg0lf.AdminOperationAnswer>);
        return _localReturnValue;
      } finally {
        await _localUniqueSession.close();
      }
    });
  }

  _ida.Stream<_imyjqkwl.BundleAnnouncement> bundleAnnouncements(
    _ist.TestSessionBuilder sessionBuilder,
  ) {
    var _localTestStreamManager =
        _ist.TestStreamManager<_imyjqkwl.BundleAnnouncement>();
    _ist.callStreamFunctionAndHandleExceptions(() async {
      var _localUniqueSession =
          (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild(
            endpoint: 'staticData',
            method: 'bundleAnnouncements',
          );
      var _localCallContext = await _endpointDispatch
          .getMethodStreamCallContext(
            createSessionCallback: (_) => _localUniqueSession,
            endpointPath: 'staticData',
            methodName: 'bundleAnnouncements',
            arguments: {},
            requestedInputStreams: [],
            serializationManager: _serializationManager,
          );
      await _localTestStreamManager.callStreamMethod(
        _localCallContext,
        _localUniqueSession,
        {},
      );
    }, _localTestStreamManager.outputStreamController);
    return _localTestStreamManager.outputStreamController.stream;
  }
}

class _AffiliationCallFutureCall {
  Future<void> sweep(
    _ist.TestSessionBuilder sessionBuilder,
    _ibelcfu3.AffiliationSweepArgs args,
  ) async {
    var _localUniqueSession =
        (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild();
    try {
      await _ibdqg5o2.AffiliationCallSweepFutureCall().invoke(
        _localUniqueSession,
        args,
      );
    } finally {
      await _localUniqueSession.close();
    }
  }

  Future<void> firstKnown(
    _ist.TestSessionBuilder sessionBuilder,
    _id0q6syb.AffiliationFirstKnownArgs args,
  ) async {
    var _localUniqueSession =
        (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild();
    try {
      await _ibdqg5o2.AffiliationCallFirstKnownFutureCall().invoke(
        _localUniqueSession,
        args,
      );
    } finally {
      await _localUniqueSession.close();
    }
  }
}

class _EsiCallLogPruneCallFutureCall {
  Future<void> run(_ist.TestSessionBuilder sessionBuilder) async {
    var _localUniqueSession =
        (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild();
    try {
      await _ibdqg5o2.EsiCallLogPruneCallRunFutureCall().invoke(
        _localUniqueSession,
        null,
      );
    } finally {
      await _localUniqueSession.close();
    }
  }
}

class _SsoSessionPruneCallFutureCall {
  Future<void> run(_ist.TestSessionBuilder sessionBuilder) async {
    var _localUniqueSession =
        (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild();
    try {
      await _ibdqg5o2.SsoSessionPruneCallRunFutureCall().invoke(
        _localUniqueSession,
        null,
      );
    } finally {
      await _localUniqueSession.close();
    }
  }
}

class _StaticDataCheckCallFutureCall {
  Future<void> run(_ist.TestSessionBuilder sessionBuilder) async {
    var _localUniqueSession =
        (sessionBuilder as _ist.InternalTestSessionBuilder).internalBuild();
    try {
      await _ibdqg5o2.StaticDataCheckCallRunFutureCall().invoke(
        _localUniqueSession,
        null,
      );
    } finally {
      await _localUniqueSession.close();
    }
  }
}
