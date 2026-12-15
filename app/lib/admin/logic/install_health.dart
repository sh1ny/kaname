import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import '../../access_control/logic/access_visibility.dart';
import '../../access_control/logic/connected_access.dart';
import '../../server/logic/server_status.dart';
import '../../static_data/data/rpc_call.dart';
import '../../static_data/logic/server_static_data_status_notifier.dart';
import '../admin_paths.dart';
import 'install_access.dart';

/// The three answers for a health check, each settling independently.
///
/// A null answer is still pending while `checking` is true.
typedef InstallHealthSnapshot = ({
  bool checking,
  ServerStatus? connection,
  RpcResult<StaticDataStatus>? staticData,
  RpcResult<AffiliationSweepReport>? sweep,
});

const InstallHealthSnapshot _empty = (
  checking: true,
  connection: null,
  staticData: null,
  sweep: null,
);

final class _HealthCheck {
  _HealthCheck(this.access);

  final InstallAccess access;
  bool recheckingAccess = false;
}

/// Owns the current health visit above the page's access-checking state.
final installHealthProvider =
    NotifierProvider<InstallHealth, InstallHealthSnapshot>(InstallHealth.new);

/// Runs one read per owner and drops results when the visit or grant changes.
final class InstallHealth extends Notifier<InstallHealthSnapshot> {
  _HealthCheck? _inFlight;

  @override
  InstallHealthSnapshot build() {
    _inFlight = null;
    final visible = ref.watch(
      connectedAccessVisibilityProvider.select(
        (path) => path == installHealthPath,
      ),
    );
    final client = visible ? ref.watch(connectedAccessClientProvider) : null;
    if (client == null) return _empty;
    ref.listen(installAccessProvider, (_, access) {
      if (_inFlight?.recheckingAccess ?? false) return;
      _inFlight = null;
      state = _empty;
      if (access != null) unawaited(check());
    });
    scheduleMicrotask(() {
      if (ref.mounted &&
          identical(client, ref.read(connectedAccessClientProvider))) {
        unawaited(check());
      }
    });
    return _empty;
  }

  /// Starts a check if one is not already running; never starts a job.
  Future<void> check() async {
    if (_inFlight != null ||
        ref.read(connectedAccessVisibilityProvider) != installHealthPath) {
      return;
    }
    final access = ref.read(installAccessProvider);
    if (access == null) return;
    var run = _inFlight = _HealthCheck(access);
    state = (
      checking: true,
      connection: state.connection,
      staticData: state.staticData,
      sweep: state.sweep,
    );
    await Future.wait([_readDependencies(run), _readTiles(run)]);
    if (!_sameVisit(run)) return;
    final renewed = run.recheckingAccess
        ? ref.read(installAccessProvider)
        : null;
    if (renewed != null) {
      // The old reads have settled. Never carry their results or refusals
      // across the grant refresh; keep only the public dependency answer.
      run = _inFlight = _HealthCheck(renewed);
      await _readTiles(run);
      if (!_sameVisit(run)) return;
    }
    _inFlight = null;
    if (ref.read(installAccessProvider) != null) {
      state = (
        checking: false,
        connection: state.connection,
        staticData: state.staticData,
        sweep: state.sweep,
      );
    }
  }

  Future<void> _readTiles(_HealthCheck run) async {
    final statusRead = ref.read(staticDataStatusClientProvider)?.read();
    final sweepRead = startRpc(
      run.access.client.affiliationSweep,
      answerTimeout: ref.read(serverCheckTimeoutProvider),
    );
    await Future.wait([
      _readStaticData(run, statusRead),
      _readSweep(run, sweepRead),
    ]);
  }

  bool _sameVisit(_HealthCheck run) =>
      ref.mounted &&
      identical(_inFlight, run) &&
      ref.read(connectedAccessVisibilityProvider) == installHealthPath &&
      identical(ref.read(connectedAccessClientProvider), run.access.client);

  bool _canShow(_HealthCheck run) =>
      _sameVisit(run) &&
      !run.recheckingAccess &&
      ref.read(installAccessProvider) == run.access;

  Future<void> _readDependencies(_HealthCheck run) async {
    await ref.read(serverStatusProvider.notifier).check();
    if (!_canShow(run)) return;
    final answer = ref.read(serverStatusProvider);
    if (answer case Connected(:final report)
        when report.postgres == DependencyStatus.down) {
      // A public database failure is not proof of our continued admission.
      // Hide every tile, but keep this visit alive through the authority read.
      run.recheckingAccess = true;
      state = _empty;
      await ref.read(connectedAccessProvider.notifier).refresh();
      if (!_sameVisit(run) || ref.read(installAccessProvider) == null) return;
    }
    state = (
      checking: true,
      connection: answer,
      staticData: state.staticData,
      sweep: state.sweep,
    );
  }

  Future<void> _readStaticData(
    _HealthCheck run,
    RpcCall<StaticDataStatus>? call,
  ) async {
    final answer =
        await call?.answer ?? const RpcUnanswered<StaticDataStatus>();
    if (!_canShow(run)) return;
    state = (
      checking: true,
      connection: state.connection,
      staticData: answer,
      sweep: state.sweep,
    );
  }

  Future<void> _readSweep(
    _HealthCheck run,
    RpcCall<AffiliationSweepReport> call,
  ) async {
    final answer = await call.answer;
    if (!_canShow(run)) return;
    final access = ref.read(connectedAccessProvider.notifier);
    switch (answer) {
      case RpcAnswered(
        value: AffiliationSweepReport(
          status: AccessStatus.denied || AccessStatus.unavailable,
        ),
      ):
        access.refuseRead(run.access.grant);
        return;
      case RpcUnanswered(:final refusal?):
        access.refuseRead(run.access.grant, refusal: refusal);
        return;
      default:
        state = (
          checking: true,
          connection: state.connection,
          staticData: state.staticData,
          sweep: answer,
        );
    }
  }
}
